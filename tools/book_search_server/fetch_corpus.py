"""Download the book list in corpus.txt from OpenITI's GitHub repositories.

    python3 fetch_corpus.py [--out corpus] [--jobs 8]

Resumable: files already present are skipped. corpus.txt lines are
"<repo>\t<path-inside-repo>".
"""
import argparse
import concurrent.futures
import os
import sys
import urllib.request

RAW = "https://raw.githubusercontent.com/OpenITI/%s/master/%s"


def load(path="corpus.txt"):
    rows = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            repo, path_in_repo = line.split("\t", 1)
            rows.append((repo, path_in_repo))
    return rows


def download(row, out_dir):
    repo, path_in_repo = row
    dest = os.path.join(out_dir, os.path.basename(path_in_repo))
    if os.path.exists(dest) and os.path.getsize(dest) > 1000:
        return "skip"
    try:
        urllib.request.urlretrieve(RAW % (repo, path_in_repo), dest)
    except Exception as exc:
        return "fail %s (%s)" % (path_in_repo, exc)
    return "ok" if os.path.getsize(dest) > 1000 else "tiny %s" % path_in_repo


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", default="corpus.txt")
    ap.add_argument("--out", default="corpus")
    ap.add_argument("--jobs", type=int, default=8)
    args = ap.parse_args()
    rows = load(args.list)
    os.makedirs(args.out, exist_ok=True)
    print("downloading %d files into %s/" % (len(rows), args.out), flush=True)
    counts = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        for i, res in enumerate(pool.map(lambda r: download(r, args.out), rows), 1):
            key = res.split()[0]
            counts[key] = counts.get(key, 0) + 1
            if res.startswith(("fail", "tiny")):
                print(res, file=sys.stderr)
            if i % 100 == 0:
                print("  %d/%d" % (i, len(rows)), flush=True)
    print("done:", counts)
    total = sum(os.path.getsize(os.path.join(args.out, f)) for f in os.listdir(args.out))
    print("corpus size: %.0f MB" % (total / 1048576))


if __name__ == "__main__":
    main()
