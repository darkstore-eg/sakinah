"""Build the SQLite FTS5 index used by the search service.

Layout (lean):
  p(id, book, author, died, page, text, source, srcfile)   -- display data only
  f  FTS5 over the normalised text, contentless             -- search only
  df(term, doc)                                             -- doc frequencies
  bookmap(book, author, source, srcfile)                    -- provenance

Usage:
    python3 build_index.py --corpus DIR [--corpus DIR ...] --out index.db
"""
import argparse
import glob
import os
import re
import sqlite3
import sys
import time

from search import chunk_text, normalize

META = re.compile(r'^#META#\s*([0-9A-Za-z._]+)\s*::\s*(.*)$')
SOURCE = re.compile(r'\.([A-Za-z]+)\d*[A-Za-z0-9]*-ara1')


def parse_file(path):
    raw = open(path, encoding='utf-8', errors='replace').read()
    meta = {}
    for line in raw.split('\n')[:200]:
        m = META.match(line)
        if m:
            meta[m.group(1)] = m.group(2).strip()
        if line.startswith('#META#Header#End#'):
            break
    return meta, raw.split('#META#Header#End#', 1)[-1]


def clean_body(body):
    out = []
    for line in body.split('\n'):
        s = line.strip()
        if not s or s.startswith('#META#'):
            continue
        if s.startswith('###'):
            out.append('\n§ ' + re.sub(r'^#+\s*\|*\s*', '', s) + '\n')
            continue
        if s.startswith('#~~') or s.startswith('~~#'):
            continue
        out.append(re.sub(r'%+', '', re.sub(r'@[A-Z]+@', '', s)))
    return '\n'.join(out)


def split_pages(body):
    parts = re.split(r'\bms(\d{3,5})\b', body)
    pages = []
    if parts[0].strip():
        pages.append(('0', parts[0]))
    for i in range(1, len(parts), 2):
        pages.append((parts[i], parts[i + 1] if i + 1 < len(parts) else ''))
    return pages


def iter_corpus(dirs):
    for d in dirs:
        for pat in ('*.mARkdown', '*-ara1'):
            for path in sorted(glob.glob(os.path.join(d, pat))):
                yield path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--corpus', action='append', required=True)
    ap.add_argument('--out', required=True)
    args = ap.parse_args()

    fresh = not os.path.exists(args.out)
    conn = sqlite3.connect(args.out)
    conn.execute('PRAGMA journal_mode=DELETE')   # crash-safe: a kill leaves a recoverable file
    conn.execute('PRAGMA synchronous=NORMAL')
    conn.execute('CREATE TABLE IF NOT EXISTS p(id INTEGER PRIMARY KEY, book, author, '
                 'died, page, text, source, srcfile)')
    conn.execute("CREATE VIRTUAL TABLE IF NOT EXISTS f USING fts5(norm, content='', "
                 "tokenize='unicode61 remove_diacritics 2')")
    conn.execute('CREATE TABLE IF NOT EXISTS done(file TEXT PRIMARY KEY)')

    started = time.time()
    pid = conn.execute('SELECT COALESCE(MAX(id),0) FROM p').fetchone()[0]
    books = conn.execute('SELECT COUNT(*) FROM done').fetchone()[0]
    already = {r[0] for r in conn.execute('SELECT file FROM done')}
    pending_fts = []
    for path in iter_corpus(args.corpus):
        base = os.path.basename(path)
        if base in already:
            continue
        try:
            meta, body = parse_file(path)
        except Exception as exc:
            print('skip %s: %s' % (base, exc), file=sys.stderr)
            continue
        book = meta.get('020.BookTITLE') or base.split('.')[1].replace('-ara1', '')
        author = (meta.get('010.AuthorNAME') or '?').split('(المتوفى')[0].strip()
        died = meta.get('011.AuthorDIED', '?')
        m = SOURCE.search(base)
        source = m.group(1) if m else 'OpenITI'
        rows = []
        for page, text in split_pages(clean_body(body)):
            for chunk in chunk_text(text):
                if len(chunk.strip()) < 100:
                    continue
                pid += 1
                rows.append((pid, book, author, died, page, chunk, source, base))
                pending_fts.append((pid, normalize(chunk)))
        if rows:
            conn.executemany('INSERT INTO p VALUES(?,?,?,?,?,?,?,?)', rows)
            conn.executemany('INSERT INTO f(rowid, norm) VALUES(?,?)', pending_fts)
            pending_fts = []
            books += 1
        conn.execute('INSERT OR IGNORE INTO done VALUES(?)', (base,))
        if books % 20 == 0:
            conn.commit()
            print('%d books, %d passages, %.0fs' % (books, pid, time.time() - started), flush=True)
    conn.commit()
    print('document frequencies...', flush=True)
    conn.execute("DROP TABLE IF EXISTS df")
    conn.execute("CREATE VIRTUAL TABLE IF NOT EXISTS v USING fts5vocab(f,'row')")
    conn.execute('CREATE TABLE df(term TEXT PRIMARY KEY, doc INT)')
    conn.execute('INSERT INTO df SELECT term, doc FROM v WHERE doc > 0.01 * ?', (pid,))
    conn.execute('DROP TABLE v')
    conn.execute('CREATE INDEX p_book ON p(book, author)')
    conn.commit()
    print('done: %d books, %d passages, %.0fs, %.0f MB' % (
        books, pid, time.time() - started, os.path.getsize(args.out) / 1048576))


if __name__ == '__main__':
    main()
