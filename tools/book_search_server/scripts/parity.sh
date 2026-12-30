#!/usr/bin/env bash
# Build a fixture index, record what search.py returns, then require the Dart
# port to return the same thing. Runs in CI and locally.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
WORK=${WORK:-$(mktemp -d)}
DB="$WORK/fixture.db"
EXPECTED="$WORK/expected.json"

echo "== building the fixture corpus and index"
python3 scripts/make_fixture.py "$WORK/corpus"
python3 build_index.py --corpus "$WORK/corpus" --out "$DB"

echo "== recording search.py output"
python3 scripts/parity.py "$DB" "$EXPECTED"

echo "== running the Dart port against the same index"
cd dart
dart pub get
SAKINA_DB="$DB" SAKINA_EXPECTED="$EXPECTED" dart test --reporter expanded
