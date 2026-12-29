#!/usr/bin/env bash
# بناء الويب. يستخدم --no-wasm-dry-run لتجنّب تحذير معروف.
set -euo pipefail
source "$(dirname "$0")/_env.sh"
cd "$REPO_ROOT/apps/web"
flutter build web --release "$@"
echo "artifact: $REPO_ROOT/apps/web/build/web ($(du -sh build/web | cut -f1))"
