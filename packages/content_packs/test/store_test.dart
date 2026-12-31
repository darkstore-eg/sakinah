import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sqlite3/sqlite3.dart';

import 'fakes.dart';

PackEntry entryFor(List<int> gzBytes, {int? unpackedBytes, String id = 'tafsir-saadi'}) =>
    PackEntry(
      id: id,
      nameAr: 'تفسير السعدي',
      descriptionAr: '',
      version: '1.0.0',
      url: Uri.parse('https://bixel-studio.pages.dev/packs/$id.db.gz'),
      sizeBytes: gzBytes.length,
      sha256: sha256OfBytes(gzBytes),
      kind: PackKind.tafsir,
      format: PackFormat.sqliteGzip,
      unpackedBytes: unpackedBytes,
      edition: const PackEdition(id: 'saadi', nameAr: 'تفسير السعدي'),
    );

/// A real SQLite database, gzipped, the way the build tool produces a pack.
({List<int> gz, int dbBytes}) makePack(Directory work) {
  final dbPath = '${work.path}/pack.db';
  tafsirDatabase(
    dbPath,
    editions: <(String, String, Map<(int, int), String>)>[
      ('saadi', 'تفسير السعدي', <(int, int), String>{(2, 255): 'آية الكرسي'}),
    ],
  );
  final dbBytes = File(dbPath).readAsBytesSync();
  return (gz: gzipped(dbBytes), dbBytes: dbBytes.length);
}

void main() {
  setUpAll(useSystemSqlite);

  late Directory root;
  late Directory work;

  setUp(() {
    root = tempDirectory('store');
    work = tempDirectory('work');
  });
  tearDown(() {
    for (final directory in <Directory>[root, work]) {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    }
  });

  test('unpacks a pack into its own directory and records it', () async {
    final pack = makePack(work);
    final download = File('${work.path}/tafsir-saadi.part')
      ..writeAsBytesSync(pack.gz);
    final store = PackStore(root: root);
    final installed = await store.install(
      entryFor(pack.gz, unpackedBytes: pack.dbBytes),
      download,
    );

    expect(installed.id, 'tafsir-saadi');
    expect(installed.editionId, 'saadi');
    expect(installed.files, <String>['tafsir-saadi.db']);
    final dbFile = File('${root.path}/tafsir-saadi/tafsir-saadi.db');
    expect(dbFile.existsSync(), isTrue);
    expect(dbFile.lengthSync(), pack.dbBytes);
    // The downloaded file is gone; the unpacked database is the pack.
    expect(download.existsSync(), isFalse);
    // And it opens as the database it claims to be.
    final db = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
    expect(
      db.select('select text from tafsir where sura = 2 and aya = 255').first['text'],
      'آية الكرسي',
    );
    db.dispose();
  });

  test('the registry survives a restart of the store', () async {
    final pack = makePack(work);
    final download = File('${work.path}/tafsir-saadi.part')
      ..writeAsBytesSync(pack.gz);
    await PackStore(root: root).install(
      entryFor(pack.gz, unpackedBytes: pack.dbBytes),
      download,
    );

    final reopened = PackStore(root: root);
    final installed = await reopened.installed();
    expect(installed, hasLength(1));
    expect(installed.single.version, '1.0.0');
    expect(reopened.databaseFile('tafsir-saadi')?.existsSync(), isTrue);
  });

  test('removing a pack removes its files and its record', () async {
    final pack = makePack(work);
    final download = File('${work.path}/tafsir-saadi.part')
      ..writeAsBytesSync(pack.gz);
    final store = PackStore(root: root);
    await store.install(entryFor(pack.gz, unpackedBytes: pack.dbBytes), download);

    await store.remove('tafsir-saadi');
    expect(Directory('${root.path}/tafsir-saadi').existsSync(), isFalse);
    expect(await store.installed(), isEmpty);
    expect(await PackStore(root: root).installed(), isEmpty);
  });

  test('a pack that unpacks to another size is refused', () async {
    final pack = makePack(work);
    final download = File('${work.path}/tafsir-saadi.part')
      ..writeAsBytesSync(pack.gz);
    await expectLater(
      PackStore(root: root).install(
        entryFor(pack.gz, unpackedBytes: pack.dbBytes + 10),
        download,
      ),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.unpackFailed,
        ),
      ),
    );
    expect(Directory('${root.path}/tafsir-saadi').existsSync(), isFalse);
    expect(await PackStore(root: root).installed(), isEmpty);
  });

  test('a file that is not a SQLite database is refused', () async {
    final bytes = List<int>.generate(4096, (index) => index % 256);
    final download = File('${work.path}/tafsir-saadi.part')
      ..writeAsBytesSync(gzipped(bytes));
    await expectLater(
      PackStore(root: root).install(entryFor(gzipped(bytes)), download),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.unpackFailed,
        ),
      ),
    );
    expect(await PackStore(root: root).installed(), isEmpty);
  });

  test('installing over an older version replaces the directory', () async {
    final pack = makePack(work);
    final store = PackStore(root: root);
    await store.install(
      entryFor(pack.gz, unpackedBytes: pack.dbBytes),
      File('${work.path}/one.part')..writeAsBytesSync(pack.gz),
    );
    await store.install(
      entryFor(pack.gz, unpackedBytes: pack.dbBytes),
      File('${work.path}/two.part')..writeAsBytesSync(pack.gz),
    );
    expect(await store.installed(), hasLength(1));
    expect(
      Directory(root.path).listSync().whereType<Directory>(),
      hasLength(1),
    );
  });
}
