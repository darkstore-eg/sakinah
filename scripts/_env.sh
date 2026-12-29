#!/usr/bin/env bash
# بيئة موحّدة لكل السكربتات. لا شيء يفترض أن الأدوات على PATH الافتراضي.
export FLUTTER_ROOT="${FLUTTER_ROOT:-/downloads/flutter}"
export JAVA_HOME="${JAVA_HOME:-/downloads/sdk/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-/downloads/sdk/android}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$FLUTTER_ROOT/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT
