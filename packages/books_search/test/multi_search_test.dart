import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// An index with the same schema the app ships and every book pack carries:
/// `p` for the passages, `f` for the full-text index.
void buildIndex(
  String path, {
  required List<(String, String, String)> passages,
}) {
  final db = sqlite3.open(path);
  db.execute('''
    CREATE TABLE p(id INTEGER PRIMARY KEY, book, author, died, page, text,
                   source, srcfile);
    CREATE VIRTUAL TABLE f USING fts5(norm, content='',
      tokenize='unicode61 remove_diacritics 2');
  ''');
  for (final (book, page, text) in passages) {
    db.execute(
      'INSERT INTO p(book, author, page, text, source, srcfile)'
      ' VALUES (?,?,?,?,?,?)',
      <Object?>[book, 'مؤلف', page, text, 'مصدر', 'file.md'],
    );
    db.execute('INSERT INTO f(rowid, norm) VALUES (?,?)', <Object?>[
      db.lastInsertRowId,
      normalize(text),
    ]);
  }
  db.dispose();
}

void main() {
  setUpAll(() {
    // The bindings look for `libsqlite3.so`; a machine with only the
    // runtime library has `libsqlite3.so.0`.
    open.overrideFor(OperatingSystem.linux, () {
      for (final name in <String>['libsqlite3.so', 'libsqlite3.so.0']) {
        try {
          return DynamicLibrary.open(name);
        } on ArgumentError {
          continue;
        }
      }
      throw StateError('no libsqlite3 on this machine');
    });
  });

  late Directory work;
  setUp(() => work = Directory.systemTemp.createTempSync('multi-search'));
  tearDown(() {
    if (work.existsSync()) work.deleteSync(recursive: true);
  });

  test('one answer covers the bundled index and an installed pack', () {
    final core = '${work.path}/core.db';
    final pack = '${work.path}/pack.db';
    buildIndex(
      core,
      passages: <(String, String, String)>[
        ('رياض الصالحين', '12', 'باب الزكاة في الذهب والفضة'),
      ],
    );
    buildIndex(
      pack,
      passages: <(String, String, String)>[
        ('تفسير السعدي', '3', 'الزكاة في الذهب تطهير للمال'),
      ],
    );

    final search = MultiBookSearch(<String>[core]);
    expect(search.paths, <String>[core]);
    final before = search.search('الزكاة الذهب', limit: 5);
    expect((before['results']! as List<Object?>), hasLength(1));

    // The pack the reader just installed is added, and its passages answer.
    search.setPaths(<String>[core, pack]);
    final after = search.search('الزكاة الذهب', limit: 5);
    final books = <String>[
      for (final hit in after['results']! as List<Object?>)
        (hit! as Map<String, dynamic>)['book'] as String,
    ];
    expect(books, contains('رياض الصالحين'));
    expect(books, contains('تفسير السعدي'));
    search.close();
  });

  test('a removed pack stops answering', () {
    final core = '${work.path}/core.db';
    final pack = '${work.path}/pack.db';
    buildIndex(
      core,
      passages: <(String, String, String)>[
        ('رياض الصالحين', '12', 'باب الزكاة'),
      ],
    );
    buildIndex(
      pack,
      passages: <(String, String, String)>[('تفسير السعدي', '3', 'الزكاة')],
    );
    final search = MultiBookSearch(<String>[core, pack]);
    expect(search.search('الزكاة', limit: 5)['results'], hasLength(2));

    search.setPaths(<String>[core]);
    final books = <String>[
      for (final hit
          in search.search('الزكاة', limit: 5)['results']! as List<Object?>)
        (hit! as Map<String, dynamic>)['book'] as String,
    ];
    expect(books, <String>['رياض الصالحين']);
    search.close();
  });

  test('the same passage in two indexes is shown once', () {
    final core = '${work.path}/core.db';
    final pack = '${work.path}/pack.db';
    const passage = ('رياض الصالحين', '12', 'باب الزكاة في الذهب');
    buildIndex(core, passages: <(String, String, String)>[passage]);
    buildIndex(pack, passages: <(String, String, String)>[passage]);
    final search = MultiBookSearch(<String>[core, pack]);
    expect(search.search('الزكاة', limit: 5)['results'], hasLength(1));
    search.close();
  });
}
