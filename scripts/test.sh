#!/usr/bin/env bash
# flutter test على كل تطبيق عنده مجلد test/. لا يختبر ما لا وجود له.
set -uo pipefail
source "$(dirname "$0")/_env.sh"
fail=0; ran=0
for app in "$REPO_ROOT"/apps/*/; do
  [ -d "$app/test" ] || continue
  count=$(find "$app/test" -name '*_test.dart' | wc -l)
  if [ "$count" -eq 0 ]; then
    echo "== test: $(basename "$app") == SKIP (no *_test.dart)"
    continue
  fi
  ran=1
  echo "== test: $(basename "$app") =="
  if ( cd "$app" && flutter test --no-pub 2>&1 ); then
    echo "   RESULT: PASS"
  else
    echo "   RESULT: FAIL"; fail=1
  fi
done
[ "$ran" -eq 0 ] && echo "no app has tests yet"
exit $fail
