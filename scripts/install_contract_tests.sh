#!/usr/bin/env bash
# ينسخ اختبارات العقد إلى الحزم متى وُجدت. لا يكتب في حزمة غير موجودة.
set -euo pipefail
source "$(dirname "$0")/_env.sh"
installed=0
copy() { # $1=package dir  $2=test file
  local pkg="$REPO_ROOT/packages/$1"
  [ -f "$pkg/pubspec.yaml" ] || { echo "skip: packages/$1 not found"; return 0; }
  mkdir -p "$pkg/test"
  cp "$REPO_ROOT/tests/contract/$2" "$pkg/test/$2"
  echo "installed: packages/$1/test/$2"
  installed=$((installed+1))
}
copy core   core_contract_test.dart
copy update update_contract_test.dart
echo "installed $installed file(s)"
