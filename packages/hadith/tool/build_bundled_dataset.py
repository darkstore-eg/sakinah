#!/usr/bin/env python3
"""Build the bundled hadith dataset from the open hadith-api dataset.

Source: https://github.com/fawazahmed0/hadith-api, branch `1`, editions
`ara-<collection>.min.json`, released under The Unlicense (public domain).
The Arabic editions carry the text with its diacritics, the section titles
the dataset ships, and the grades the dataset copies from its own sources,
each with the scholar it belongs to.

What this script does NOT do: it does not translate, summarise, repair,
re-punctuate or re-order anything. `arabic_text` is the source string as it
arrives. A record with no grade in the source keeps `hadith_grade: null`.

Run:  python3 tool/build_bundled_dataset.py --cache /tmp/hd
"""

import argparse
import datetime as dt
import hashlib
import json
import pathlib
import urllib.request

# Pinned source. A different commit means a different dataset, so the commit
# is part of the provenance written into the bundle.
SOURCE_REPO = "fawazahmed0/hadith-api"
SOURCE_REF = "1"
SOURCE_LICENSE = "The Unlicense (public domain)"
CDN = f"https://cdn.jsdelivr.net/gh/{SOURCE_REPO}@{SOURCE_REF}/editions"

# The collections the section ships, in reading order. The Arabic collection
# name is a display label for a known collection, not part of the source
# data; the dataset's own English name is kept in the provenance document.
COLLECTIONS = [
    ("bukhari", "صحيح البخاري"),
    ("muslim", "صحيح مسلم"),
    ("abudawud", "سنن أبي داود"),
    ("tirmidhi", "جامع الترمذي"),
    ("nasai", "سنن النسائي"),
    ("ibnmajah", "سنن ابن ماجه"),
    ("malik", "موطأ مالك"),
]

DATASET_ID = "sakinah-hadith-sunnah-open"
DATASET_VERSION = "1.0.0"
GENERATED_AT = "2026-12-30T00:00:00Z"

ATTRIBUTION = (
    "بيانات من مجموعة مفتوحة (fawazahmed0/hadith-api، رخصة The Unlicense) "
    "والنص منقول فيها عن sunnah.com. الحالة: غير متحقَّق منه — لم يراجع "
    "أي مراجع شرعي هذه النسخة داخل التطبيق. الأحكام المذكورة منقولة عن "
    "أصحابها كما وردت في المصدر."
)


LICENCE = {
    "source_name": "sunnah.com",
    "basis": (
        f"مجموعة {SOURCE_REPO} (فرع {SOURCE_REF}) برخصة {SOURCE_LICENSE}: "
        "تسمح بالنسخ والتوزيع والاستخدام لأي غرض. النص منقول في المجموعة عن "
        "sunnah.com، ولم يصدر إذن منفصل من sunnah.com لهذا التضمين."
    ),
    "granted_by": f"{SOURCE_REPO} (The Unlicense)",
    "granted_on": "2026-06-03T04:16:49Z",
    "expires_on": None,
    "attribution": ATTRIBUTION,
}


def fetch(collection: str, cache: pathlib.Path) -> dict:
    cache.mkdir(parents=True, exist_ok=True)
    target = cache / f"ara-{collection}.json"
    if not target.exists():
        url = f"{CDN}/ara-{collection}.min.json"
        print(f"  fetching {url}")
        with urllib.request.urlopen(url, timeout=180) as response:
            target.write_bytes(response.read())
    return json.loads(target.read_text(encoding="utf-8"))


def section_title(metadata: dict, section: object) -> str | None:
    if section is None:
        return None
    title = metadata.get("sections", {}).get(str(section))
    if not title:
        return None
    return title.strip() or None


def source_url(collection: str, number: int, verified: set) -> str:
    """The link a reader gets for this record.

    A deep link (sunnah.com/<collection>:<number>) is only written when that
    exact number has been checked against the page and recorded in
    tool/link_checks.json. Otherwise the link goes to the
    collection's page: a link that lands on the wrong hadith is worse than a
    link that lands on the collection.
    """
    if (collection, number) in verified:
        return f"https://sunnah.com/{collection}:{number}"
    return f"https://sunnah.com/{collection}"


def record(collection: str, book_name: str, metadata: dict, hadith: dict, verified: set) -> dict:
    text = hadith["text"].strip()
    grades = [g for g in hadith.get("grades", []) if g.get("grade") and g.get("name")]
    primary = grades[0] if grades else None
    number = hadith["hadithnumber"]
    return {
        "id": f"sunnah.com:{collection}:{number}",
        "arabic_text": text,
        "narrator": None,
        "book_name": book_name,
        "chapter_name": section_title(metadata, hadith.get("reference", {}).get("book")),
        "hadith_number": str(number),
        "hadith_grade": primary["grade"] if primary else None,
        "scholar_name": primary["name"] if primary else None,
        "source_name": "sunnah.com",
        "source_url": source_url(collection, number, verified),
        "takhrij": None,
        "language": "ar",
        "verification_status": "NOT_VERIFIED",
        "last_verified_at": None,
        "rulings": [
            {"grade": g["grade"], "scholar_name": g["name"]} for g in grades[1:]
        ],
        "text_is_complete": True,
        "truncation_note": None,
        "content_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", default="/tmp/hd")
    parser.add_argument("--out", default="assets/hadith", help="asset directory")
    parser.add_argument("--report", default=None, help="write counts as JSON here")
    args = parser.parse_args()

    cache = pathlib.Path(args.cache)
    out = pathlib.Path(args.out)
    (out / "books").mkdir(parents=True, exist_ok=True)

    checks_path = pathlib.Path(__file__).resolve().parent / "link_checks.json"
    checks = (
        json.loads(checks_path.read_text(encoding="utf-8"))
        if checks_path.exists()
        else {"checked": []}
    )
    verified = {
        (c["collection"], int(c["number"]))
        for c in checks["checked"]
        if c.get("matched")
    }

    collections_index = []
    total = 0
    graded = 0
    biggest = (0, "")

    for collection, book_name in COLLECTIONS:
        data = fetch(collection, cache)
        metadata = data.get("metadata", {})
        section_names = metadata.get("sections", {})
        by_section: dict[int, list[dict]] = {}
        for hadith in data["hadiths"]:
            if not hadith.get("text", "").strip():
                continue
            section = hadith.get("reference", {}).get("book", 0)
            by_section.setdefault(section, []).append(hadith)

        books = []
        for section in sorted(by_section):
            hadiths = by_section[section]
            records = [
                record(collection, book_name, metadata, h, verified) for h in hadiths
            ]
            numbers = [int(h["hadithnumber"]) for h in hadiths]
            bundle = {
                "schema_version": 1,
                "dataset_id": f"{DATASET_ID}:{collection}:{section}",
                "dataset_version": DATASET_VERSION,
                "generated_at": GENERATED_AT,
                "licences": [LICENCE],
                "records": records,
                "curated_ids": [],
            }
            payload = json.dumps(bundle, ensure_ascii=False, separators=(",", ":"))
            book_id = f"{collection}-{section}"
            path = out / "books" / f"{book_id}.json"
            path.write_text(payload, encoding="utf-8")
            size = len(payload.encode("utf-8"))
            if size > biggest[0]:
                biggest = (size, book_id)
            books.append(
                {
                    "id": book_id,
                    "section": section,
                    "name": section_names.get(str(section)) or None,
                    "first": min(numbers),
                    "last": max(numbers),
                    "hadiths": len(records),
                    "graded": sum(1 for r in records if r["hadith_grade"]),
                    "bytes": size,
                    "sha256": hashlib.sha256(payload.encode("utf-8")).hexdigest(),
                }
            )
            total += len(records)
            graded += sum(1 for r in records if r["hadith_grade"])

        collections_index.append(
            {
                "id": collection,
                "name_ar": book_name,
                "name_source": metadata.get("name"),
                "hadiths": sum(b["hadiths"] for b in books),
                "graded": sum(b["graded"] for b in books),
                "bytes": sum(b["bytes"] for b in books),
                "books": books,
            }
        )
        print(f"{collection}: {len(books)} books, {sum(b['hadiths'] for b in books)} hadiths")

    manifest = {
        "schema_version": 1,
        "dataset_id": DATASET_ID,
        "dataset_version": DATASET_VERSION,
        "generated_at": GENERATED_AT,
        "licences": [LICENCE],
        "collections": collections_index,
    }
    manifest_path = out / "manifest.json"
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )

    report = {
        "dataset_id": DATASET_ID,
        "dataset_version": DATASET_VERSION,
        "records": total,
        "with_grade": graded,
        "without_grade": total - graded,
        "collections": len(collections_index),
        "books": sum(len(c["books"]) for c in collections_index),
        "manifest_bytes": manifest_path.stat().st_size,
        "largest_book": {"id": biggest[1], "bytes": biggest[0]},
        "per_collection": {
            c["id"]: {
                "name_ar": c["name_ar"],
                "books": len(c["books"]),
                "hadiths": c["hadiths"],
                "graded": c["graded"],
                "bytes": c["bytes"],
            }
            for c in collections_index
        },
    }
    if args.report:
        pathlib.Path(args.report).write_text(json.dumps(report, ensure_ascii=False, indent=2))
    print(json.dumps({k: v for k, v in report.items() if k != "per_collection"}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
