#!/usr/bin/env bash
# flutter analyze على كل تطبيق موجود. يفشل لو أي تحذير ظهر.
set -uo pipefail
source "$(dirname "$0")/_env.sh"
fail=0
for app in "$REPO_ROOT"/apps/*/; do
  [ -f "$app/pubspec.yaml" ] || continue
  name="$(basename "$app")"
  echo "== analyze: $name =="
  if ( cd "$app" && flutter analyze --no-pub 2>&1 ); then
    echo "   RESULT: PASS"
  else
    echo "   RESULT: FAIL"; fail=1
  fi
done
exit $fail
