import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sqlite3/sqlite3.dart';

import 'fakes.dart';

void main() {
  setUpAll(useSystemSqlite);

  late Directory work;
  late Database db;

  setUp(() {
    work = tempDirectory('tafsir');
    final path = '${work.path}/tafsir.db';
    tafsirDatabase(
      path,
      editions: <(String, String, Map<(int, int), String>)>[
        (
          'muyassar',
          'التفسير الميسر',
          <(int, int), String>{
            (1, 1): 'أبتدئ قراءتي باسم الله',
            (2, 255): 'آية الكرسي',
          },
        ),
        (
          'saadi',
          'تفسير السعدي',
          <(int, int), String>{(2, 255): 'تفسير السعدي لآية الكرسي'},
        ),
      ],
    );
    db = sqlite3.open(path, mode: OpenMode.readOnly);
  });

  tearDown(() {
    db.dispose();
    if (work.existsSync()) work.deleteSync(recursive: true);
  });

  test('reads the editions the database carries, in their own order', () {
    final library = TafsirLibrary.fromDatabases(<Database>[db]);
    expect(library.editions.map((edition) => edition.id), <String>[
      'muyassar',
      'saadi',
    ]);
    expect(library.editions.first.nameAr, 'التفسير الميسر');
    expect(library.editions.first.isBundled, isTrue);
    library.dispose();
  });

  test('answers sura:aya for the edition that was asked for', () {
    final library = TafsirLibrary.fromDatabases(<Database>[db]);
    expect(
      library.textFor(editionId: 'muyassar', sura: 2, aya: 255),
      'آية الكرسي',
    );
    expect(
      library.textFor(editionId: 'saadi', sura: 2, aya: 255),
      'تفسير السعدي لآية الكرسي',
    );
    // An ayah this edition does not cover is a miss, not a fault.
    expect(library.textFor(editionId: 'saadi', sura: 1, aya: 1), isNull);
    expect(library.textFor(editionId: 'missing', sura: 1, aya: 1), isNull);
    library.dispose();
  });

  test('a pack added at runtime answers, and stops answering when removed', () {
    final bundled = sqlite3.open(
      '${work.path}/tafsir.db',
      mode: OpenMode.readOnly,
    );
    final library = TafsirLibrary.fromDatabases(<Database>[bundled]);
    final packPath = '${work.path}/pack.db';
    tafsirDatabase(
      packPath,
      editions: <(String, String, Map<(int, int), String>)>[
        (
          'ibn-kathir',
          'تفسير ابن كثير',
          <(int, int), String>{(1, 1): 'ابن كثير'},
        ),
      ],
    );

    library.addPack(packId: 'tafsir-ibn-kathir', path: packPath);
    expect(library.edition('ibn-kathir')?.nameAr, 'تفسير ابن كثير');
    expect(library.edition('ibn-kathir')?.packId, 'tafsir-ibn-kathir');
    expect(
      library.textFor(editionId: 'ibn-kathir', sura: 1, aya: 1),
      'ابن كثير',
    );

    library.removePack('tafsir-ibn-kathir');
    expect(library.edition('ibn-kathir'), isNull);
    expect(library.textFor(editionId: 'ibn-kathir', sura: 1, aya: 1), isNull);
    // The bundled text is untouched.
    expect(
      library.textFor(editionId: 'muyassar', sura: 2, aya: 255),
      'آية الكرسي',
    );
    library.dispose();
  });

  test(
    'a pack file that will not open does not cost the reader the bundled text',
    () {
      final bundled = sqlite3.open(
        '${work.path}/tafsir.db',
        mode: OpenMode.readOnly,
      );
      final library = TafsirLibrary.fromDatabases(<Database>[bundled]);
      final broken = File('${work.path}/broken.db')
        ..writeAsStringSync('not a database');
      library.addPack(packId: 'broken', path: broken.path);
      expect(library.edition('muyassar'), isNotNull);
      expect(library.edition('broken'), isNull);
      library.dispose();
    },
  );
}
