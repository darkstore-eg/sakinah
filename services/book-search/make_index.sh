#!/bin/sh
# Build the search index from scratch with one command.
#   sh make_index.sh   ->  ./corpus (26 books) + ./data/index.db
set -e
mkdir -p data corpus
python3 fetch_corpus.py --list core_corpus.txt --out corpus
python3 fetch_archive.py --list archive_corpus.txt --out corpus
python3 build_index.py --corpus corpus --out data/index.db
echo "index ready:"
ls -lh data/index.db
