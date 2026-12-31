#!/usr/bin/env python3
"""Write updates/latest.json — the manifest the app reads to find updates.

`.github/workflows/build-apk.yml` calls this in the same run that publishes
the APK, so the manifest cannot describe a release that does not exist and
cannot go stale.

The minimum supported version is carried over from the manifest already in
the tree unless --minimum is passed: a release must never force-update
everyone by accident. Raising it is a deliberate, reviewed edit.

Run it by hand to check the output:

    python3 scripts/write_update_manifest.py \
        --version-name 1.1.0 --version-code 2 \
        --tag apk-run-6 --repository darkstore-eg/sakinah \
        --changelog-file /tmp/changelog.txt --size-bytes 89078805 --out /tmp/latest.json
"""

import argparse
import datetime
import json
import pathlib
import re
import sys

MAX_CHANGELOG_LINES = 12
MAX_CHANGELOG_CHARS = 600

SEMVER = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:[-+].*)?$")


def read_changelog(path):
    """The first few commit subjects, as bullets. Never longer than a glance."""
    text = pathlib.Path(path).read_text(encoding="utf-8", errors="replace")
    lines = [line.strip() for line in text.splitlines()]
    lines = [line for line in lines if line]
    out, total = [], 0
    for line in lines[:MAX_CHANGELOG_LINES]:
        item = "• " + line
        if total + len(item) > MAX_CHANGELOG_CHARS:
            break
        out.append(item)
        total += len(item) + 1
    return "\n".join(out)


def existing_minimum(path):
    try:
        data = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(data, dict):
        return None
    for key in ("minimum_supported_version", "minimum"):
        value = data.get(key)
        if isinstance(value, str) and value.strip():
            return value.strip()
    return None


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--changelog-file", required=True)
    parser.add_argument("--asset", default="app-release.apk")
    parser.add_argument("--size-bytes", type=int, default=None)
    parser.add_argument("--out", required=True)
    parser.add_argument("--minimum", default=None)
    parser.add_argument("--date", default=None)
    args = parser.parse_args(argv)

    if not SEMVER.match(args.version_name):
        sys.exit(f"version name is not SemVer: {args.version_name!r}")
    if args.version_code <= 0:
        sys.exit(f"version code must be positive: {args.version_code}")

    minimum = args.minimum or existing_minimum(args.out) or args.version_name
    if not SEMVER.match(minimum):
        sys.exit(f"minimum supported version is not SemVer: {minimum!r}")

    manifest = {
        "schema": 1,
        "latest_version": args.version_name,
        "latest_version_code": args.version_code,
        "minimum_supported_version": minimum,
        "download_url": (
            f"https://github.com/{args.repository}"
            f"/releases/download/{args.tag}/{args.asset}"
        ),
        "download_size_bytes": args.size_bytes,
        "changelog": read_changelog(args.changelog_file),
        "release_date": args.date or datetime.date.today().isoformat(),
    }

    out = pathlib.Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"wrote {out}")
    print(out.read_text(encoding="utf-8"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
