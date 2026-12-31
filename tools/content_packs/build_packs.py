#!/usr/bin/env python3
"""Build SAKINA content packs (and the bundled tafsir asset) from source text.

A tafsir pack is one SQLite database, gzipped. The app downloads it, checks
its size and sha256, unpacks it into the pack's own directory, and reads it
through the same schema the bundled asset uses — so adding a tafsir is a
catalog entry plus a file, never a code change.

Schema (identical in the bundled asset and in every pack):

    meta(k TEXT PRIMARY KEY, v TEXT)
    edition(id TEXT PRIMARY KEY, name_ar TEXT, author_ar TEXT,
            source TEXT, licence TEXT, sort_order INTEGER)
    tafsir(edition_id TEXT, sura INTEGER, aya INTEGER, text TEXT,
           PRIMARY KEY (edition_id, sura, aya)) WITHOUT ROWID

meta keys the app reads:
    schema      the tafsir document schema, currently 1
    edition_id  the edition this file carries (informational; the app reads
                the edition table, so one file may carry several editions)

Usage
-----

    # 1. Fetch the source text (per-surah JSON files from the tafsir_api dump)
    ./build_packs.py fetch --slug ar-tafsir-muyassar --out /tmp/src/muyassar

    # 2. Build the bundled asset the APK ships (Al-Muyassar)
    ./build_packs.py bundle \
        --source /tmp/src/muyassar --edition muyassar \
        --name 'التفسير الميسر' --author 'نخبة من العلماء — مجمع الملك فهد' \
        --source-url 'https://qul.tarteel.ai/resources/tafsir/38' \
        --licence 'نصّ التفسير الميسر كما تنشره مكتبة القرآن (QUL)؛ الكتب الكلاسيكية في الملك العام' \
        --out ../../apps/mobile/assets/tafsir/muyassar.db.gz

    # 3. Build the downloadable packs
    ./build_packs.py pack --source /tmp/src/saadi --edition saadi ... \
        --id tafsir-saadi --version 1.0.0 --out dist/tafsir-saadi.db.gz

    # 4. Write the catalog the CDN serves
    ./build_packs.py catalog --base https://bixel-studio.pages.dev/packs/ \
        --out dist/index.json dist/tafsir-saadi.db.gz dist/tafsir-ibn-kathir.db.gz

Every step prints what it produced (bytes, sha256) so the numbers in the
catalog and in the app can be checked against the files.
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import os
import sqlite3
import sys
import tempfile
import urllib.request

SCHEMA = 1

DDL = """
PRAGMA page_size = 4096;
CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT NOT NULL);
CREATE TABLE edition(
  id TEXT PRIMARY KEY,
  name_ar TEXT NOT NULL,
  author_ar TEXT,
  source TEXT,
  licence TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE tafsir(
  edition_id TEXT NOT NULL,
  sura INTEGER NOT NULL,
  aya INTEGER NOT NULL,
  text TEXT NOT NULL,
  PRIMARY KEY (edition_id, sura, aya)
) WITHOUT ROWID;
"""


def die(message: str) -> "None":
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


def sha256_of(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read_source(source: str) -> list[tuple[int, int, str]]:
    """Read the tafsir text: a directory of per-surah JSON files, or one file.

    Each record is ``{"surah": 1, "ayah": 1, "text": "..."}``. The surah and
    ayah fields are accepted under the usual spellings so a new dump does not
    need a code change.
    """
    records: list[tuple[int, int, str]] = []

    def take(payload: object) -> None:
        if not isinstance(payload, list):
            die("a source file must hold a JSON list of records")
        for item in payload:
            if not isinstance(item, dict):
                die("a source record must be a JSON object")
            sura = item.get("surah", item.get("sura", item.get("sora")))
            aya = item.get("ayah", item.get("aya", item.get("verse")))
            text = item.get("text", item.get("tafsir"))
            if sura is None or aya is None or text is None:
                die(f"a source record is missing surah/ayah/text: {item!r:.120}")
            text = str(text).strip()
            if not text:
                die(f"empty tafsir text at {sura}:{aya}")
            records.append((int(sura), int(aya), text))

    if os.path.isdir(source):
        names = sorted(
            (name for name in os.listdir(source) if name.endswith(".json")),
            key=lambda name: int(name.split(".")[0]) if name.split(".")[0].isdigit() else 0,
        )
        if not names:
            die(f"no .json files in {source}")
        for name in names:
            with open(os.path.join(source, name), encoding="utf-8") as handle:
                take(json.load(handle))
    else:
        with open(source, encoding="utf-8") as handle:
            take(json.load(handle))

    if not records:
        die(f"{source} holds no records")
    keys = {(sura, aya) for sura, aya, _ in records}
    if len(keys) != len(records):
        die(f"{source} repeats a sura:aya pair")
    return records


def write_database(
    records: list[tuple[int, int, str]],
    out: str,
    *,
    edition_id: str,
    name_ar: str,
    author_ar: str,
    source_url: str,
    licence: str,
    sort_order: int = 0,
) -> None:
    if os.path.exists(out):
        os.remove(out)
    db = sqlite3.connect(out)
    try:
        db.executescript(DDL)
        db.execute(
            "INSERT INTO edition(id, name_ar, author_ar, source, licence, sort_order)"
            " VALUES (?,?,?,?,?,?)",
            (edition_id, name_ar, author_ar, source_url, licence, sort_order),
        )
        db.executemany(
            "INSERT INTO tafsir(edition_id, sura, aya, text) VALUES (?,?,?,?)",
            ((edition_id, sura, aya, text) for sura, aya, text in records),
        )
        db.executemany(
            "INSERT INTO meta(k, v) VALUES (?,?)",
            [
                ("schema", str(SCHEMA)),
                ("edition_id", edition_id),
                ("name_ar", name_ar),
                ("author_ar", author_ar),
                ("source", source_url),
                ("licence", licence),
                ("ayat", str(len(records))),
            ],
        )
        db.commit()
        db.execute("VACUUM")
    finally:
        db.close()
    print(f"database: {out} ({os.path.getsize(out)} bytes, {len(records)} ayat)")


def gzip_file(src: str, dst: str) -> None:
    """Compress to the highest level: these files are written once and read
    once per install, so the time is worth the bytes."""
    with open(src, "rb") as raw, gzip.open(dst, "wb", compresslevel=9) as packed:
        for chunk in iter(lambda: raw.read(1 << 20), b""):
            packed.write(chunk)
    print(f"packed:   {dst} ({os.path.getsize(dst)} bytes)")


def cmd_fetch(args: argparse.Namespace) -> None:
    os.makedirs(args.out, exist_ok=True)
    base = args.base.rstrip("/")
    fetched = 0
    for sura in range(1, 115):
        url = f"{base}/{args.slug}/{sura}.json"
        target = os.path.join(args.out, f"{sura}.json")
        try:
            with urllib.request.urlopen(url, timeout=30) as answer:
                payload = answer.read()
        except OSError as problem:
            die(f"could not fetch {url}: {problem}")
        with open(target, "wb") as handle:
            handle.write(payload)
        fetched += 1
    print(f"fetched {fetched} sura files into {args.out}")


def cmd_build(args: argparse.Namespace, *, packed: bool) -> int:
    records = read_source(args.source)
    work = args.out if not packed else args.out + ".db"
    if not packed and not work.endswith(".db"):
        die("an unpacked build must end in .db")
    directory = os.path.dirname(os.path.abspath(work))
    os.makedirs(directory, exist_ok=True)
    write_database(
        records,
        work,
        edition_id=args.edition,
        name_ar=args.name,
        author_ar=args.author,
        source_url=args.source_url,
        licence=args.licence,
    )
    unpacked = os.path.getsize(work)
    if packed:
        gzip_file(work, args.out)
        os.remove(work)
    print(f"sha256:   {sha256_of(args.out)}")
    print(f"size:     {os.path.getsize(args.out)}")
    return unpacked


def cmd_bundle(args: argparse.Namespace) -> None:
    cmd_build(args, packed=True)


def cmd_pack(args: argparse.Namespace) -> None:
    unpacked = cmd_build(args, packed=True)
    write_pack_meta(
        args.out,
        {
            "id": args.id,
            "version": args.version,
            "description": args.description,
            "name_ar": args.name,
            "author_ar": args.author,
            "source": args.source_url,
            "licence": args.licence,
            "edition": args.edition,
            "unpacked_size": unpacked,
            "books": [b for b in args.books.split(",") if b.strip()],
        },
    )


def cmd_catalog(args: argparse.Namespace) -> None:
    """Write the catalog the app reads, from the pack files themselves.

    Nothing here is typed by hand: the size and the sha256 come from the file
    that will be served, so the app can only ever accept the bytes it was
    told about.
    """
    entries = []
    for path in args.packs:
        meta = read_pack_meta(path)
        entries.append(
            {
                "id": meta["id"],
                "name": meta["name_ar"],
                "description": meta["description"],
                "kind": "tafsir",
                "format": "sqlite-gz",
                "version": meta["version"],
                "size": os.path.getsize(path),
                "unpacked_size": meta["unpacked_size"],
                "sha256": sha256_of(path),
                "url": args.base.rstrip("/") + "/" + os.path.basename(path),
                "file": os.path.basename(path),
                "books": meta["books"],
                "edition": {
                    "id": meta["edition"],
                    "name_ar": meta["name_ar"],
                    "author_ar": meta["author_ar"],
                    "source": meta["source"],
                    "licence": meta["licence"],
                },
            }
        )
    document = {"schema": 1, "updated_at": args.updated_at, "packs": entries}
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(document, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(f"catalog:  {args.out} ({len(entries)} pack(s))")


def read_pack_meta(path: str) -> dict:
    """Read the edition row out of a pack file, so the catalog is written from
    the pack and not from a second set of numbers."""
    meta_path = path + ".meta.json"
    if os.path.exists(meta_path):
        with open(meta_path, encoding="utf-8") as handle:
            return json.load(handle)
    die(f"missing {meta_path}: run `pack` to write it beside the pack")


def write_pack_meta(path: str, meta: dict) -> None:
    with open(path + ".meta.json", "w", encoding="utf-8") as handle:
        json.dump(meta, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def main(argv: list[str]) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    fetch = sub.add_parser("fetch", help="download one edition's per-surah JSON")
    fetch.add_argument("--slug", required=True)
    fetch.add_argument("--out", required=True)
    fetch.add_argument(
        "--base",
        default="https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@v1.4.1/tafsir",
    )
    fetch.set_defaults(run=cmd_fetch)

    for name, run, help_text in (
        ("bundle", cmd_bundle, "build the tafsir asset the APK ships"),
        ("pack", cmd_pack, "build one downloadable tafsir pack"),
    ):
        build = sub.add_parser(name, help=help_text)
        build.add_argument("--source", required=True)
        build.add_argument("--edition", required=True)
        build.add_argument("--name", required=True)
        build.add_argument("--author", default="")
        build.add_argument("--source-url", default="")
        build.add_argument("--licence", default="")
        build.add_argument("--out", required=True)
        if name == "pack":
            build.add_argument("--id", required=True)
            build.add_argument("--version", default="1.0.0")
            build.add_argument("--description", default="")
            build.add_argument("--books", default="")
        build.set_defaults(run=run)

    catalog = sub.add_parser("catalog", help="write the CDN catalog")
    catalog.add_argument("--base", required=True)
    catalog.add_argument("--out", required=True)
    catalog.add_argument("--updated-at", default="")
    catalog.add_argument("packs", nargs="+")
    catalog.set_defaults(run=cmd_catalog)

    args = parser.parse_args(argv)
    args.run(args)


if __name__ == "__main__":
    main(sys.argv[1:])
