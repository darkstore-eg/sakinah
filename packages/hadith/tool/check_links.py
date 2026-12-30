#!/usr/bin/env python3
"""Re-check the hadith links the app ships, against the pages they point at.

`packages/hadith/tool/link_checks.json` is the record: for every
sampled number it says which page was opened, when, and whether that page
showed the same hadith. This script re-runs those checks and reports any
number that used to match and no longer does.

The pages are not fetched here. sunnah.com answers a plain HTTP client with
403, so the pages are read once by a tool that can read them and cached as
JSON (`--pages`); this script only compares and records.

Run:  python3 tool/check_links.py --cache /tmp/hd --pages /tmp/pages
      python3 tool/check_links.py ... --write     # update the record
"""

import argparse
import datetime as dt
import glob
import json
import pathlib
import re

TASHKEEL = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]")

# The whole hadith text has to be on the page. A page that carries part of it
# is not the page for this number.
MATCH_THRESHOLD = 0.9


def normalize(text):
    text = TASHKEEL.sub("", text)
    text = re.sub(r"[إأآا]", "ا", text)
    text = re.sub(r"[ىي]", "ي", text)
    text = re.sub(r"ة", "ه", text)
    text = re.sub(r"[^\u0621-\u064A\s]", " ", text)
    return text.split()


def load_pages(directory):
    """url -> page text, from the cached page reads."""
    pages = {}
    for path in sorted(glob.glob(str(pathlib.Path(directory) / "*.json"))):
        for item in json.load(open(path)):
            url = item.get("url")
            if url:
                pages[url] = item.get("text") or ""
    return pages


def load_hadiths(cache, collection, wanted):
    """number -> hadith text, for the numbers this record asks about."""
    path = pathlib.Path(cache) / f"ara-{collection}.json"
    found = {}
    for hadith in json.load(open(path))["hadiths"]:
        number = hadith["hadithnumber"]
        if number in wanted:
            found[number] = hadith["text"]
    return found


def overlap(hadith_text, page_text):
    words = set(normalize(hadith_text))
    if not words:
        return 0.0
    return round(len(words & set(normalize(page_text))) / len(words), 3)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", default="/tmp/hd")
    parser.add_argument("--pages", default="/tmp/pages")
    parser.add_argument(
        "--record",
        default="packages/hadith/tool/link_checks.json",
        help="the file that holds the recorded decisions",
    )
    parser.add_argument("--write", action="store_true", help="write the record back")
    args = parser.parse_args()

    record_path = pathlib.Path(args.record)
    record = json.loads(record_path.read_text(encoding="utf-8"))
    pages = load_pages(args.pages)

    now = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    broken = []
    unchecked = []
    changed = 0

    by_collection = {}
    for entry in record["checked"]:
        by_collection.setdefault(entry["collection"], set()).add(int(entry["number"]))

    texts = {c: load_hadiths(args.cache, c, wanted) for c, wanted in by_collection.items()}

    for entry in record["checked"]:
        collection = entry["collection"]
        number = int(entry["number"])
        url = entry["url"]
        page = pages.get(url)
        if page is None:
            # No cached page for this one now; the record stands as it was.
            unchecked.append((collection, number))
            continue
        text = texts[collection].get(number)
        if text is None:
            unchecked.append((collection, number))
            continue
        score = overlap(text, page)
        matched = score >= MATCH_THRESHOLD
        if matched != entry["matched"]:
            if entry["matched"]:
                broken.append((collection, number, entry["word_overlap"], score))
            entry["matched"] = matched
            entry["checked_at"] = now
            changed += 1
        entry["word_overlap"] = score

    for collection, numbers in by_collection.items():
        entries = [e for e in record["checked"] if e["collection"] == collection]
        matched = sum(1 for e in entries if e["matched"])
        record["collections"][collection]["matched"] = matched
        record["collections"][collection]["deep_links"] = matched == len(entries)

    print(f"{len(record['checked'])} recorded checks")
    print(f"{len(unchecked)} without a cached page or text (record unchanged)")
    print(f"{changed} verdict(s) changed")
    for collection, number, before, after in broken:
        print(f"BROKEN {collection}:{number} was matched ({before}), now {after}")

    if args.write and changed:
        record_path.write_text(
            json.dumps(record, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print(f"wrote {record_path}")

    return 1 if broken else 0


if __name__ == "__main__":
    raise SystemExit(main())
