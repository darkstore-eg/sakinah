#!/usr/bin/env bash
# فحص بيئة SAKINA — يسجّل الإصدارات والنواتج الفعلية.
# الاستخدام: ./scripts/env_check.sh [--write]
set -uo pipefail

FLUTTER_BIN="${FLUTTER_BIN:-/downloads/flutter/bin}"
export PATH="$FLUTTER_BIN:$PATH"
OUT=""
[ "${1:-}" = "--write" ] && OUT="docs/env/env_check_output.txt"

run() {
  echo "### \$ $*"
  # shellcheck disable=SC2068
  "$@" 2>&1 || echo "(exit=$?)"
  echo
}

main() {
  echo "SAKINA environment check"
  echo "date: $(date -Iseconds)"
  echo
  run uname -a
  run bash -c 'grep PRETTY_NAME /etc/os-release'
  run git --version
  run node --version
  run npm --version
  run java -version
  run python3 --version
  run flutter --version
  run dart --version
  run flutter doctor -v
}

if [ -n "$OUT" ]; then
  mkdir -p "$(dirname "$OUT")"
  main | tee "$OUT"
else
  main
fi
