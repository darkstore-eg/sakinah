#!/usr/bin/env bash
# يعيد بناء بيئة SAKINA من الصفر على صندوق Ubuntu نظيف.
# كل الأدوات تُنصَّب كملفات مضغوطة لأن الصندوق بلا root وبلا sudo.
# الاستخدام: ./scripts/bootstrap_env.sh
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.4}"
JDK_MAJOR="${JDK_MAJOR:-17}"
SDK_ROOT="${SDK_ROOT:-/downloads/sdk}"
FLUTTER_ROOT="${FLUTTER_ROOT:-/downloads/flutter}"
ANDROID_API="${ANDROID_API:-36}"
BUILD_TOOLS="${BUILD_TOOLS:-36.0.0}"

echo "== 1/5 Flutter ${FLUTTER_VERSION} =="
if [ ! -x "$FLUTTER_ROOT/bin/flutter" ]; then
  curl -fsSL -o /tmp/flutter.tar.xz \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  mkdir -p "$(dirname "$FLUTTER_ROOT")"
  tar xf /tmp/flutter.tar.xz -C "$(dirname "$FLUTTER_ROOT")"
  rm -f /tmp/flutter.tar.xz
fi
git config --global --add safe.directory "$FLUTTER_ROOT" || true
export PATH="$FLUTTER_ROOT/bin:$PATH"
flutter --disable-analytics >/dev/null 2>&1 || true

echo "== 2/5 JDK ${JDK_MAJOR} =="
if [ ! -x "$SDK_ROOT/jdk${JDK_MAJOR}/bin/java" ]; then
  mkdir -p "$SDK_ROOT"
  curl -fsSL -o /tmp/jdk.tar.gz \
    "https://api.adoptium.net/v3/binary/latest/${JDK_MAJOR}/ga/linux/x64/jdk/hotspot/normal/eclipse"
  mkdir -p "$SDK_ROOT/jdk${JDK_MAJOR}"
  tar xzf /tmp/jdk.tar.gz -C "$SDK_ROOT/jdk${JDK_MAJOR}" --strip-components=1
  rm -f /tmp/jdk.tar.gz
fi
export JAVA_HOME="$SDK_ROOT/jdk${JDK_MAJOR}"
export PATH="$JAVA_HOME/bin:$PATH"

echo "== 3/5 Android SDK =="
if [ ! -x "$SDK_ROOT/android/cmdline-tools/latest/bin/sdkmanager" ]; then
  mkdir -p "$SDK_ROOT/android/cmdline-tools"
  curl -fsSL -o /tmp/cmdline.zip \
    "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
  ( cd "$SDK_ROOT/android/cmdline-tools" && unzip -q /tmp/cmdline.zip && mv cmdline-tools latest )
  rm -f /tmp/cmdline.zip
fi
export ANDROID_HOME="$SDK_ROOT/android"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager "platform-tools" "platforms;android-${ANDROID_API}" "build-tools;${BUILD_TOOLS}" >/dev/null

flutter config --android-sdk "$ANDROID_HOME" >/dev/null 2>&1 || true

echo "== 4/5 verify =="
flutter doctor -v

echo "== 5/5 pub get =="
# كل تطبيق وكل حزمة: dart format/analyze/test بياخدوا language version من
# .dart_tool/package_config.json، ومن غيره النتيجة مش حقيقية.
found=0
for f in "$(dirname "$0")"/../packages/*/pubspec.yaml "$(dirname "$0")"/../apps/*/pubspec.yaml; do
  [ -f "$f" ] || continue
  d="$(cd "$(dirname "$f")" && pwd)"
  echo "--- $d"
  ( cd "$d" && flutter pub get >/dev/null )
  found=$((found + 1))
done
echo "pub get done for $found package(s)/app(s)"

cat <<'NOTE'

للبناء بعد كده، اضبط في كل جلسة:
  export JAVA_HOME=/downloads/sdk/jdk17
  export ANDROID_HOME=/downloads/sdk/android
  export ANDROID_SDK_ROOT=$ANDROID_HOME
  export PATH="/downloads/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"

ملاحظة: JDK 11 الافتراضي في النظام لا يكفي — AGP 9.3.1 يحتاج 17+.
NOTE
