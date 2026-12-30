#!/usr/bin/env bash
# لا قياس بلا pub get.
#
# dart format و flutter analyze و flutter test بياخدوا language version من
# .dart_tool/package_config.json. لو الملف مش موجود (الحزمة ما اتعملهاش
# pub get)، الفورميتر بيرجع لأحدث لغة عند الـSDK بدل اللغة المعلنة في
# pubspec، فيقول إن ملفات محتاجة تنسيق على شجرة نضيفة أصلًا. ونفس الحكاية
# بتخلي analyze يشوف اعتماديات مش محلولة.
#
# السكربت بيوقف بخطأ واضح بدل ما يدّي نتيجة مش حقيقية.
set -uo pipefail
source "$(dirname "$0")/_env.sh"

missing=0
for dir in "$REPO_ROOT"/apps/*/ "$REPO_ROOT"/packages/*/; do
  [ -f "$dir/pubspec.yaml" ] || continue
  if [ ! -f "$dir/.dart_tool/package_config.json" ]; then
    echo "::error::$(basename "$dir"): no .dart_tool/package_config.json"
    echo "   run: ( cd ${dir#"$REPO_ROOT"/} && flutter pub get )"
    missing=$((missing + 1))
  fi
done

if [ "$missing" -ne 0 ]; then
  cat >&2 <<'MSG'
قياس مرفوض: pub get ناقص في الحزم اللي فوق.
شغّل ./scripts/bootstrap_env.sh، أو flutter pub get في كل apps/* و packages/*،
وبعدها أعِد الأمر. النتيجة من غير pub get مش حقيقية.
MSG
  exit 1
fi
exit 0
