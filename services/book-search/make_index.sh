#!/bin/sh
# Build the search index from scratch with one command.
#   sh make_index.sh            -> ./corpus + ./data/index.db
set -e
mkdir -p data
python3 fetch_corpus.py --out corpus
python3 build_index.py --corpus corpus --out data/index.db
ls -lh data/index.db
echo "index ready: data/index.db"
