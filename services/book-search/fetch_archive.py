"""Fetch the books that are not in OpenITI's GitHub mirror.

They live inside the per-century ZIPs of the OpenITI 2025.1.9 release mirrored
on archive.org. Instead of downloading whole archives (hundreds of MB each),
this reads the ZIP's central directory over HTTP range requests and pulls only
the members listed in archive_corpus.txt ("<century-zip>\t<filename>").

    python3 fetch_archive.py [--list archive_corpus.txt] [--out corpus]
"""
import argparse
import io
import os
import sys
import time
import zipfile

from remotezip import HttpFile

BASE = ("https://archive.org/download/openiti-islamicate-corpus-texts/"
        "2025.1.9/openiti-%s-ara1-Arab.zip")


def open_zip(century, attempts=6):
    for attempt in range(attempts):
        try:
            handle = HttpFile(BASE % century)
            return zipfile.ZipFile(io.BufferedReader(handle, buffer_size=1 << 21))
        except Exception as exc:
            print("  %s: attempt %d failed (%s)" % (century, attempt + 1, str(exc)[:60]),
                  file=sys.stderr, flush=True)
            time.sleep(2 + attempt)
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", default="archive_corpus.txt")
    ap.add_argument("--out", default="corpus")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    wanted = {}
    with open(args.list, encoding="utf-8") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            century, name = line.split("\t", 1)
            wanted.setdefault(century, []).append(name)

    total = sum(len(v) for v in wanted.values())
    print("fetching %d files from %d archives" % (total, len(wanted)), flush=True)
    done = 0
    for century, names in wanted.items():
        todo = [n for n in names
                if not (os.path.exists(os.path.join(args.out, n))
                        and os.path.getsize(os.path.join(args.out, n)) > 1000)]
        if not todo:
            done += len(names)
            print("  %s: already present" % century, flush=True)
            continue
        zf = open_zip(century)
        if zf is None:
            print("  %s: FAILED to open archive" % century, file=sys.stderr)
            continue
        members = {n.split("/")[-1]: n for n in zf.namelist()}
        for name in todo:
            member = members.get(name)
            if member is None:
                print("  %s: %s not in archive" % (century, name), file=sys.stderr)
                continue
            dest = os.path.join(args.out, name)
            with zf.open(member) as src, open(dest, "wb") as dst:
                dst.write(src.read())
            done += 1
            print("  %s: %s (%.1f MB)" % (century, name, os.path.getsize(dest) / 1048576),
                  flush=True)
    print("archive fetch done: %d/%d" % (done, total))


if __name__ == "__main__":
    main()
