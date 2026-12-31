#!/usr/bin/env bash
# يحوّل صفحات المصحف من PNG إلى WebP lossless قبل البناء، عشان حجم التنزيل.
#
#   ./scripts/optimize_mushaf_pages.sh          # حوّل (آمن يتكرر)
#   ./scripts/optimize_mushaf_pages.sh --check   # افحص الحالة بس، ما تحوّلش
#
# ليه: 604 صفحة PNG بعمق 1-bit = 33.6 MB، وهي أكبر بند في أصول التطبيق. نفس
# الصفحات كـWebP lossless = 26.3 MB (−7.0 MiB، −22%) بنفس البكسلات تمامًا.
# الصور مش بتتحوّل في git: السكربت بيتشغّل في نسخة البناء، فالمستودع يفضل خفيف
# والـAPK ينزل أصغر.
#
# الأمان:
#   * كل صفحة بتتحوّل، وبتتفتح تاني، وبتتقارن بالأصل بكسل-بكسل
#     (`compare -metric AE`). أي فرق ≠ 0 بيفشّل التشغيل.
#   * PNG مش بيتشال غير في آخر خطوة، بعد ما كل صفحة تتحوّل وتتأكد. لو حصل فشل،
#     السكربت بيشيل ملفات الـWebP اللي عملها ويسيب الشجرة PNG زي ما كانت —
#     فالبناء يكمّل بالـPNG بدل ما يقع، وما بيتحزمش الاتنين مع بعض.
#   * التشغيل اللي بيتقطع (كونتينر بيتقفل، مهلة بتخلص) بيسيب زوج PNG+WebP لكل
#     صفحة خلصت، والتشغيل اللي بعده بيكمّل من عنده: بيعيد فحص الأزواج الموجودة
#     بدل ما يحوّلها تاني.
#
# الاستخدام في البناء: لو السكربت رجّع 0، ابنِ بـ
#   --dart-define=SAKINA_MUSHAF_WEBP=true
# عشان `AssetMushafPages` يقرأ `.webp`. من غير التعريف، القارئ بيقرأ `.png`
# زي الأصل — فشيك أوت عادي من غير السكربت شغال عادي.
#
# SAKINA_MUSHAF_PAGES: مسار بديل لمجلد الصفحات. للتجربة على نسخة صغيرة،
# والبناء ما بيستخدمهاش.
set -uo pipefail
source "$(dirname "$0")/_env.sh"

pages="${SAKINA_MUSHAF_PAGES:-$REPO_ROOT/packages/quran/assets/pages}"
check_only=0
[ "${1:-}" = "--check" ] && check_only=1

say() { printf '%s\n' "$*"; }
die() { printf '%s\n' "$*" >&2; exit 1; }

[ -d "$pages" ] || die "FAIL: no page directory at $pages"

count() { find "$pages" -maxdepth 1 -name "*.$1" | wc -l; }
png_count=$(count png)
webp_count=$(count webp)

if [ "$png_count" -eq 0 ] && [ "$webp_count" -eq 0 ]; then
  die "FAIL: no mushaf pages found in $pages"
fi
if [ "$png_count" -eq 0 ]; then
  say "== mushaf pages: already WebP ($webp_count files), nothing to do"
  exit 0
fi
if [ "$check_only" -eq 1 ]; then
  say "== mushaf pages: $png_count PNG files, conversion not run (--check)"
  exit 1
fi

# ImageMagick موجود على صور GitHub runners. `magick` (7.x) أو `convert` (6.x).
if command -v magick >/dev/null 2>&1; then
  IM=magick
elif command -v convert >/dev/null 2>&1; then
  IM=convert
else
  die "FAIL: ImageMagick not found (need magick or convert); the build will use the PNGs"
fi
command -v compare >/dev/null 2>&1 ||
  die "FAIL: ImageMagick compare not found, so no page can be verified; the build will use the PNGs"
export IM

tmp="$(mktemp -d)"
export SAKINA_MUSHAF_TMP="$tmp"

# صفحة واحدة: حوّل لو لزم، وبعدها اتأكد إن الـWebP هو نفس بكسلات الـPNG.
# بيكتب علامة نجاح في $SAKINA_MUSHAF_TMP/<name>.ok.
optimize_one() {
  local png="$1" name webp staged diff magic
  name="$(basename "$png" .png)"
  webp="$(dirname "$png")/$name.webp"
  staged="$SAKINA_MUSHAF_TMP/$name.webp"
  if [ ! -s "$webp" ]; then
    # lossless صريح: من غير -define webp:lossless=true الإخراج بيبقى lossy
    # وبيكبر (مقاس أكبر من الـPNG نفسه).
    #
    # مسار الخروج لازم ينتهي بـ`.webp`: ImageMagick بيختار الصيغة من الامتداد،
    # ومسار زي `001.webp.tmp` بيخلّيه يكتب PNG سليم — بنفس البكسلات، ففحص
    # الـpixels بيعجب بيه، والملف بيتسمى .webp وهو مش WebP. عشان كده الفحص
    # التحتاني بيتأكد من البايتات نفسها.
    if ! "$IM" "$png" -define webp:lossless=true -quality 100 "$staged" \
        2>"$SAKINA_MUSHAF_TMP/$name.err"; then
      rm -f "$staged"
      printf 'CONVERT-FAILED %s\n' "$name" >&2
      return 1
    fi
    magic="$(head -c 12 "$staged" | tail -c 4)"
    if [ "$magic" != "WEBP" ]; then
      rm -f "$staged"
      printf 'NOT-WEBP %s (output starts with %s)\n' "$name" "$(head -c 4 "$staged" 2>/dev/null)" >&2
      return 1
    fi
    mv "$staged" "$webp" || return 1
  fi
  magic="$(head -c 12 "$webp" | tail -c 4)"
  if [ "$magic" != "WEBP" ]; then
    printf 'NOT-WEBP %s\n' "$name" >&2
    return 1
  fi
  diff="$("$IM" compare -metric AE "$png" "$webp" null: 2>&1)"
  case "$diff" in
    0*) : >"$SAKINA_MUSHAF_TMP/$name.ok" ;;
    *)
      printf 'PIXELS-DIFFER %s (%s differing pixels)\n' "$name" "$diff" >&2
      return 1
      ;;
  esac
}
export -f optimize_one

jobs="$(nproc 2>/dev/null || echo 2)"
[ "$jobs" -gt 4 ] && jobs=4
say "== mushaf pages: $png_count PNG -> WebP lossless ($jobs at a time)"
started=$(date +%s)

find "$pages" -maxdepth 1 -name '*.png' -print0 |
  xargs -0 -n 1 -P "$jobs" bash -c 'optimize_one "$1"' _ 2>"$tmp/failures.log"

verified=$(find "$tmp" -maxdepth 1 -name '*.ok' | wc -l)

if [ "$verified" -ne "$png_count" ]; then
  tail -5 "$tmp/failures.log" >&2
  # رجوع كامل: شيل كل WebP ليه PNG مقابل، وسيب أي WebP مش من شغلنا.
  removed=0
  for webp in "$pages"/*.webp; do
    [ -e "$webp" ] || continue
    png="${webp%.webp}.png"
    if [ -e "$png" ]; then
      rm -f "$webp" && removed=$((removed + 1))
    fi
  done
  rm -rf "$tmp"
  die "FAIL: verified $verified of $png_count pages; removed $removed partial .webp file(s), the tree is PNG-only again and the build will use the PNGs"
fi

before=0
after=0
for png in "$pages"/*.png; do
  name="$(basename "$png" .png)"
  before=$((before + $(stat -c%s "$png")))
  after=$((after + $(stat -c%s "$pages/$name.webp")))
done

# كل الصفحات اتأكدت: دلوقتي بس نشيل الـPNG.
for png in "$pages"/*.png; do
  rm -f "$png" || die "FAIL: could not remove $png"
done

rm -rf "$tmp"
secs=$(( $(date +%s) - started ))
say "== mushaf pages: $png_count converted and verified in ${secs}s"
say "   before: $before bytes"
say "   after:  $after bytes"
say "   saved:  $((before - after)) bytes"
say ""
say "build with: --dart-define=SAKINA_MUSHAF_WEBP=true"
exit 0
