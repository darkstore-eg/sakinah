#!/usr/bin/env bash
# بناء APK. الافتراضي debug. استخدم --release للنسخة النهائية.
# تحذير: الذاكرة محدودة (1.9 GiB). لا تشغّل بناءين في نفس الوقت.
set -euo pipefail
source "$(dirname "$0")/_env.sh"
cd "$REPO_ROOT/apps/mobile"
flutter build apk "$@"
find build/app/outputs -name '*.apk' -exec ls -la {} \;
