#!/usr/bin/env bash
# Entrypoint for a panel / bot host (Pterodactyl and friends) or any plain
# process box. No root, no systemd, no docker: python3 and a writable folder.
#
#   bash start.sh              # build the index if it is missing, then serve
#   BUILD_ONLY=1 bash start.sh # build the index and exit
#
# Environment (all optional except PORT, which the panel normally injects):
#   PORT              port to listen on            (default 8080)
#   SAKINA_HOST       bind address                 (default 0.0.0.0: the panel proxies to us)
#   SAKINA_INDEX      index file                   (default data/index.db)
#   SAKINA_DAILY_CAP  whole-service daily ceiling  (default 20000)
#   BOOKS             build only the first N books (default: the full 26)
#
# The build is resumable: killed halfway, the next run continues from the books
# already in the index instead of starting over.
set -Eeuo pipefail
cd "$(dirname "$0")"

PORT="${PORT:-8080}"
HOST="${SAKINA_HOST:-0.0.0.0}"
INDEX="${SAKINA_INDEX:-data/index.db}"
export PYTHONUNBUFFERED=1
export SAKINA_INDEX="$INDEX"
export SAKINA_HOST="$HOST"
export PORT

log() { printf '[start] %s\n' "$*"; }

command -v python3 >/dev/null 2>&1 || { log "python3 is not on PATH in this container"; exit 1; }
python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' \
  || { log "python3 is older than 3.10 ($(python3 -V 2>&1))"; exit 1; }

if [ ! -s "$INDEX" ]; then
  log "no index at $INDEX: building it now (about 5-10 minutes the first time)"
  mkdir -p corpus "$(dirname "$INDEX")"
  python3 -u fetch_corpus.py --list core_corpus.txt --out corpus \
    || { log "download from GitHub failed (is outbound network blocked?)"; exit 1; }
  python3 -u fetch_archive.py --list archive_corpus.txt --out corpus \
    || log "archive.org mirror failed; continuing with the GitHub books only"
  if [ -n "${BOOKS:-}" ]; then
    log "BOOKS=$BOOKS: trimming the corpus for a small build"
    ls corpus/*.mARkdown corpus/*-ara1 2>/dev/null | sort | tail -n +$((BOOKS + 1)) | xargs -r rm -f
  fi
  python3 -u build_index.py --corpus corpus --out "$INDEX" \
    || { log "index build failed"; exit 1; }
  [ -s "$INDEX" ] || { log "index file is missing after the build"; exit 1; }
fi

idx_size=$(du -hL "$INDEX" 2>/dev/null | cut -f1 || echo "?")
corpus_size=$([ -d corpus ] && du -sh corpus 2>/dev/null | cut -f1 || true)
log "index ready: ${idx_size:-?} index, ${corpus_size:-no} corpus"

if [ "${BUILD_ONLY:-0}" = "1" ]; then
  log "BUILD_ONLY=1: build finished, not starting the server"
  exit 0
fi

log "serving on $HOST:$PORT"
exec python3 -u app.py
