#!/usr/bin/env bash
# بوابة تسليم: تفحص zip وصلك من زميل قبل ما يدخل المستودع.
#
#   ./scripts/verify_delivery.sh <zip>            # فحص + بوابة كاملة
#   ./scripts/verify_delivery.sh <zip> --no-gate  # فحص المحتوى بس
#
# الفحص: سلامة الأرشيف، مسارات خطرة، symlink مطلق، محتوى ممنوع، ثم ينسخ
# الملفات فوق نسخة مؤقتة من الفرع الحالي ويشغّل format + analyze + tests.
# مفيش كتابة على المستودع الحقيقي: كل حاجة في مجلد مؤقت بيتشال في الآخر.
set -uo pipefail
source "$(dirname "$0")/_env.sh"

zip_path="${1:-}"
mode="${2:-}"
[ -n "$zip_path" ] || { echo "usage: verify_delivery.sh <zip> [--no-gate]" >&2; exit 2; }
[ -f "$zip_path" ] || { echo "FAIL: no such file: $zip_path" >&2; exit 2; }

say() { printf '%s\n' "$*"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# كل حاجة ممنوعة تخرج مع تسليم: مخرجات بناء، ملفات جهاز/IDE، lockfiles،
# وأي ملف توقيع أو مفتاح.
# #890: local.properties و*.iml و.kotlin/ و.gradle/ و.idea/ وPodfile.lock
#       كانوا بيعدّوا "نظيف" — نفس أسباب رفض تسليم STEP 1 في #737.
# #920: *.keystore وkey.properties وxcuserdata/ وPods/ كانوا بيعدّوا،
#       والمطابقة كانت حساسة لحالة الحروف فـLocal.properties كان بيفلت.
#       المطابقة بقت case-insensitive، والقائمة اتوسّعت لملفات التوقيع
#       (.p12 .pfx .p8 .mobileprovision) و.secrets/ و.netrc و.env.*
#       وgoogle-services.json مستثنى بقصد: Flutter بيحتفظ بيه في المستودع
#       ومحمي باسم الحزمة وبصمة الشهادة، فمنعه كان هيعمل إنذار كاذب.
# #953: قفل نسخ التطبيقات (apps/*/pubspec.lock) بيتحفظ في git عن قصد، والعكس
#       في الحزم. القاعدة بتمنع packages/*/pubspec.lock بس، فأي تسليم فيه
#       تطبيق كامل مايرجعش FAIL ظلم.
FORBIDDEN_RE='(^|/)(build|\.dart_tool|node_modules|\.gradle|\.kotlin|\.idea|xcuserdata|Pods|secrets)/|\.(apk|pem|key|jks|keystore|iml|p12|pfx|p8|mobileprovision)$|(^|/)(\.env(\.[^/]*)?|local\.properties|podfile\.lock|key\.properties|\.netrc)$|(^|/)packages/[^/]+/pubspec\.lock$'

say "== delivery: $(basename "$zip_path")"
say "   bytes:  $(stat -c%s "$zip_path")"
say "   sha256: $(sha256sum "$zip_path" | cut -d' ' -f1)"

say "== 1/5 archive integrity"
unzip -tq "$zip_path" >/dev/null || fail "zip is corrupt"
say "   ok ($(unzip -Z1 "$zip_path" | grep -vc '/$') files)"

say "== 2/5 dangerous paths"
if unzip -Z1 "$zip_path" | grep -qE '(^/|(^|/)\.\./)'; then
  unzip -Z1 "$zip_path" | grep -E '(^/|(^|/)\.\./)' | head -5
  fail "absolute or .. paths in the archive"
fi
say "   none"

say "== 3/5 absolute symlinks"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
unzip -q "$zip_path" -d "$tmp/x" || fail "could not extract the archive"
abs_links="$(find "$tmp/x" -type l -lname '/*' -printf '%p -> %l\n' 2>/dev/null)"
if [ -n "$abs_links" ]; then
  printf '%s\n' "$abs_links" | head -5
  fail "the archive carries absolute symlinks"
fi
say "   none"

say "== 4/5 forbidden content"
bad=$(unzip -Z1 "$zip_path" | grep -iE "$FORBIDDEN_RE" || true)
if [ -n "$bad" ]; then
  printf '%s\n' "$bad" | head -10
  fail "delivery carries build artifacts, machine/IDE files, lockfiles or credential-shaped files"
fi
say "   none"

if [ "$mode" = "--no-gate" ]; then say "== content checks only, gate skipped"; exit 0; fi

say "== 5/5 gate on a scratch copy"
scratch="$tmp/repo"
git clone -q --no-hardlinks "$REPO_ROOT" "$scratch" || fail "could not clone the repo"
( cd "$scratch" && git checkout -q -B delivery-check ) || fail "could not create the scratch branch"

# ننسخ محتوى التسليم فوق النسخة المؤقتة. فشل النسخ = FAIL: قبل كده كان
# `|| true` فالبوابة كانت تكمّل على شجرة نضيفة وتطلع PASS على حاجة مش موجودة.
while read -r entry; do
  cp -a "$tmp/x/$entry" "$scratch/" || fail "could not copy '$entry' into the scratch copy"
done < <( cd "$tmp/x" && find . -mindepth 1 -maxdepth 1 -printf '%f\n' )

touched=$( cd "$scratch" && git status --porcelain | wc -l )
[ "$touched" -gt 0 ] || fail "the delivery changed nothing in the tree"
say "   touched: $touched path(s)"

# النسخة المؤقتة بتبدأ من غير تبعيات: من غير pub get كل تحليل بيفشل بإن
# الحزم مش موجودة، وده مش عيب في التسليم.
for d in "$scratch"/packages/*/ "$scratch"/apps/*/; do
  [ -f "$d/pubspec.yaml" ] || continue
  ( cd "$d" && flutter pub get >/dev/null 2>&1 ) || fail "pub get failed in ${d#$scratch/}"
done
say "   pub get: ok"

# أهداف الـformat من اللي موجود فعلًا: فرع مفيهوش tests/ مش مفروض يفشل.
targets=()
for d in apps packages tests; do [ -d "$scratch/$d" ] && targets+=("$d"); done
[ ${#targets[@]} -gt 0 ] || fail "no apps/, packages/ or tests/ in the repo"
( cd "$scratch" && dart format --set-exit-if-changed "${targets[@]}" >/tmp/vd-format.log 2>&1 ) \
  || { say "   format: FAIL"; tail -5 /tmp/vd-format.log; say "== VERDICT: FAIL"; exit 1; }
say "   format: ok (${targets[*]})"

rc=0
( cd "$scratch" && ./scripts/analyze.sh >/tmp/vd-analyze.log 2>&1 ) \
  || { rc=1; say "   analyze: FAIL"; grep -E "error|warning" /tmp/vd-analyze.log | head -10; }
[ $rc -eq 0 ] && say "   analyze: $(grep -c 'RESULT: PASS' /tmp/vd-analyze.log) PASS"

( cd "$scratch" && ./scripts/test.sh >/tmp/vd-test.log 2>&1 ) \
  || { rc=1; say "   tests: FAIL"; grep -E "FAIL|failed" /tmp/vd-test.log | head -10; }
[ $rc -eq 0 ] && say "   tests: $(grep -c 'RESULT: PASS' /tmp/vd-test.log) PASS"

say "== files the delivery touches"
( cd "$scratch" && git status --porcelain | head -20 | sed 's/^/   /' )

if [ $rc -eq 0 ]; then say "== VERDICT: PASS"; else say "== VERDICT: FAIL"; fi
exit $rc
