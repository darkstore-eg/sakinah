#!/usr/bin/env bash
# بيئة موحّدة لكل السكربتات. لا شيء يفترض أن الأدوات على PATH الافتراضي.
export FLUTTER_ROOT="${FLUTTER_ROOT:-/downloads/flutter}"
export JAVA_HOME="${JAVA_HOME:-/downloads/sdk/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-/downloads/sdk/android}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
# لا نضيف إلى PATH مسارًا غير موجود: FLUTTER_ROOT أو JAVA_HOME خاطئ كان بيخفي
# الأدوات الحقيقية ويكسّر كل السكربتات بدل ما يفشل بخطأ واضح.
for _p in "$FLUTTER_ROOT/bin" "$JAVA_HOME/bin" "$ANDROID_HOME/platform-tools"; do
  case ":$PATH:" in
    *":$_p:"*) ;;
    *) [ -d "$_p" ] && PATH="$_p:$PATH" ;;
  esac
done
export PATH
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT
