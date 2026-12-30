"""Build an on-device search pack: one SQLite FTS5 file plus its licence.

    python3 make_pack.py --corpus corpus --out pack/core.db --name core --books "الأذكار,رياض الصالحين"

The pack is the same index the server uses, so the Dart layer only has to
reproduce search.py's query normalisation and ranking, not the index format.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile

LICENCE = """هذا الملف يحتوي نصوصًا من مشروع OpenITI المفتوح.
الترخيص: CC BY-NC-SA 4.0 — https://creativecommons.org/licenses/by-nc-sa/4.0/
المصدر: https://zenodo.org/records/18613982
يُمنع الاستخدام التجاري. أي عمل مشتق يُنشر بنفس الترخيص.
"""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--name", default="core")
    ap.add_argument("--books", default="", help="comma separated file-name fragments; empty = every file in --corpus")
    args = ap.parse_args()

    tmp = tempfile.mkdtemp()
    try:
        src = os.path.join(tmp, "corpus")
        os.makedirs(src)
        keep = [b.strip() for b in args.books.split(",") if b.strip()]
        used = []
        for name in sorted(os.listdir(args.corpus)):
            if keep and not any(k in name for k in keep):
                continue
            path = os.path.join(args.corpus, name)
            if not os.path.isfile(path):
                continue
            shutil.copy(path, os.path.join(src, name))
            used.append(name)
        if not used:
            raise SystemExit("no corpus files matched")
        os.makedirs(os.path.dirname(os.path.abspath(args.out)) or ".", exist_ok=True)
        subprocess.run([sys.executable, "build_index.py", "--corpus", src, "--out", args.out], check=True)
        meta = {
            "name": args.name,
            "books": used,
            "bytes": os.path.getsize(args.out),
            "sha256": hashlib.sha256(open(args.out, "rb").read()).hexdigest(),
            "licence": "CC BY-NC-SA 4.0",
            "source": "OpenITI 2025.1.9",
        }
        with open(args.out + ".json", "w", encoding="utf-8") as fh:
            json.dump(meta, fh, ensure_ascii=False, indent=2)
        with open(args.out + ".LICENCE.txt", "w", encoding="utf-8") as fh:
            fh.write(LICENCE)
        print(json.dumps({k: meta[k] for k in ("name", "bytes", "sha256")}, ensure_ascii=False))
        print("books:", len(used))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
