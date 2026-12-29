#!/usr/bin/env bash
# flutter test على كل تطبيق وكل حزمة عندها *_test.dart.
# الحزم تُكتشف تلقائيًا: أي packages/*/pubspec.yaml.
# لا يختبر ما لا وجود له: مجلد بلا اختبارات يُذكر SKIP ولا يُحسب فشلًا.
set -uo pipefail
source "$(dirname "$0")/_env.sh"
fail=0; ran=0
for dir in "$REPO_ROOT"/apps/*/ "$REPO_ROOT"/packages/*/; do
  [ -f "$dir/pubspec.yaml" ] || continue
  name="$(basename "$dir")"
  kind=$([ "${dir#*/apps/}" != "$dir" ] && echo app || echo package)
  if [ ! -d "$dir/test" ]; then
    echo "== test: $name ($kind) == SKIP (no test/ directory)"
    continue
  fi
  count=$(find "$dir/test" -name '*_test.dart' | wc -l)
  if [ "$count" -eq 0 ]; then
    echo "== test: $name ($kind) == SKIP (no *_test.dart)"
    continue
  fi
  ran=$((ran+1))
  echo "== test: $name ($kind) == $count file(s)"
  if ( cd "$dir" && flutter test --no-pub 2>&1 ); then
    echo "   RESULT: PASS"
  else
    echo "   RESULT: FAIL"; fail=1
  fi
done
[ "$ran" -eq 0 ] && echo "no test targets found"
exit $fail
