#!/usr/bin/env bash
# flutter test على كل تطبيق وكل حزمة عندها *_test.dart.
# الحزم تُكتشف تلقائيًا: أي packages/*/pubspec.yaml.
# لا يختبر ما لا وجود له: مجلد بلا اختبارات يُذكر SKIP ولا يُحسب فشلًا.
set -uo pipefail
source "$(dirname "$0")/_env.sh"

# لا قياس بلا pub get: من غير .dart_tool/package_config.json الفورميتر بيرجع
# لأحدث لغة عند الـSDK والنتيجة تبقى مش حقيقية.
bash "$(dirname "$0")/require_pub_get.sh" || exit 1

# اختبارات العقد مصدرها tests/contract/ وتُثبَّت في الحزم قبل التشغيل،
# حتى لا تعيش نسختان متطابقتان في git.
_install="$(dirname "$0")/install_contract_tests.sh"
[ -x "$_install" ] && "$_install" >/dev/null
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
