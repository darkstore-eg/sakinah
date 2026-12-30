#!/usr/bin/env bash
# flutter analyze على كل تطبيق وكل حزمة موجودة فعليًا.
# الحزم تُكتشف تلقائيًا: أي packages/*/pubspec.yaml. لا شيء يُفترض وجوده.
set -uo pipefail
source "$(dirname "$0")/_env.sh"

# لا قياس بلا pub get: من غير .dart_tool/package_config.json الفورميتر بيرجع
# لأحدث لغة عند الـSDK والنتيجة تبقى مش حقيقية.
bash "$(dirname "$0")/require_pub_get.sh" || exit 1
fail=0; checked=0
for dir in "$REPO_ROOT"/apps/*/ "$REPO_ROOT"/packages/*/; do
  [ -f "$dir/pubspec.yaml" ] || continue
  checked=$((checked+1))
  name="$(basename "$dir")"
  kind=$([ "${dir#*/apps/}" != "$dir" ] && echo app || echo package)
  echo "== analyze: $name ($kind) =="
  if ( cd "$dir" && flutter analyze --no-pub 2>&1 ); then
    echo "   RESULT: PASS"
  else
    echo "   RESULT: FAIL"; fail=1
  fi
done
[ "$checked" -eq 0 ] && echo "no pubspec.yaml found"
exit $fail
