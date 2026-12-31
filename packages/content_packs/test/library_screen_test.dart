import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'fakes.dart';

/// A pack the manager can install: a real SQLite database, gzipped.
({List<int> gz, int dbBytes, String sha}) buildPack(Directory work) {
  final path = '${work.path}/pack.db';
  tafsirDatabase(
    path,
    editions: <(String, String, Map<(int, int), String>)>[
      ('saadi', 'تفسير السعدي', <(int, int), String>{(1, 1): 'تفسير'}),
    ],
  );
  final dbBytes = File(path).readAsBytesSync();
  final gz = gzipped(dbBytes);
  return (gz: gz, dbBytes: dbBytes.length, sha: sha256OfBytes(gz));
}

String catalogFor(({List<int> gz, int dbBytes, String sha}) pack) =>
    '{"schema":1,"packs":[{"id":"tafsir-saadi","name":"تفسير السعدي",'
    '"description":"تيسير الكريم الرحمن","kind":"tafsir",'
    '"format":"sqlite-gz","version":"1.0.0","size":${pack.gz.length},'
    '"unpacked_size":${pack.dbBytes},"sha256":"${pack.sha}",'
    '"url":"https://bixel-studio.pages.dev/packs/tafsir-saadi.db.gz",'
    '"edition":{"id":"saadi","name_ar":"تفسير السعدي"}}]}';

/// The sheet and the library are normally inside a route, which supplies
/// the Material ancestor the chips and buttons draw on. The test supplies
/// the same one.
Widget wrap(Widget child) => MaterialApp(
  theme: sakinaTheme(),
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(useSystemSqlite);

  late Directory root;
  late Directory work;

  setUp(() {
    root = tempDirectory('library');
    work = tempDirectory('library-work');
  });
  tearDown(() {
    for (final directory in <Directory>[root, work]) {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    }
  });

  PackManager managerFor(
    ({List<int> gz, int dbBytes, String sha}) pack, {
    FakePackServer? server,
  }) => PackManager(
    store: PackStore(root: root),
    downloader: PackDownloader(
      get: (server ?? FakePackServer(pack.gz)).http,
      directory: root,
    ),
    catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
    catalogFetch: FakeCatalog(catalogFor(pack)).fetch,
  );

  testWidgets(
    'a pack that is not installed says its size and offers a download',
    (tester) async {
      final pack = buildPack(work);
      final manager = managerFor(pack);
      await tester.runAsync(manager.refresh);
      await tester.pumpWidget(wrap(SakinaLibraryScreen(manager: manager)));
      await tester.pump();

      expect(find.text('تفسير السعدي'), findsOneWidget);
      expect(find.text('مش منزّلة'), findsOneWidget);
      expect(find.text(formatBytes(pack.gz.length)), findsOneWidget);
      expect(find.text('تنزيل'), findsOneWidget);
      manager.dispose();
    },
  );

  testWidgets(
    'after the download the row says it is installed and offers a delete',
    (tester) async {
      final pack = buildPack(work);
      final manager = managerFor(pack);
      await tester.runAsync(() async {
        await manager.refresh();
        await manager.install('tafsir-saadi');
      });
      await tester.pumpWidget(wrap(SakinaLibraryScreen(manager: manager)));
      await tester.pump();

      expect(find.text('منزّلة وشغالة'), findsOneWidget);
      expect(find.text('مسح'), findsOneWidget);
      manager.dispose();
    },
  );

  testWidgets(
    'the tafsir sheet shows the installed text and offers the one it lacks',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          SakinaTafsirSheet(
            reference: 'سورة البقرة • آية ٢٥٥',
            initialId: 'muyassar',
            options: const <TafsirOption>[
              TafsirOption(
                id: 'muyassar',
                nameAr: 'التفسير الميسر',
                installed: true,
              ),
              TafsirOption(
                id: 'saadi',
                nameAr: 'تفسير السعدي',
                installed: false,
                sizeBytes: 4765492,
              ),
            ],
            read: (editionId) => editionId == 'muyassar' ? 'آية الكرسي' : null,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('سورة البقرة • آية ٢٥٥'), findsOneWidget);
      expect(find.text('آية الكرسي'), findsOneWidget);

      // The text that is not on the device says how big it is instead of
      // showing a blank page.
      await tester.tap(find.text('تفسير السعدي'));
      await tester.pump();
      expect(find.text('تفسير السعدي مش منزّل على جهازك.'), findsOneWidget);
      expect(find.textContaining('٤٫٥ ميجا'), findsOneWidget);
      expect(find.text('نزّله من المكتبة'), findsOneWidget);
    },
  );

  testWidgets('an ayah this edition does not cover says so', (tester) async {
    await tester.pumpWidget(
      wrap(
        SakinaTafsirSheet(
          reference: 'آية ٧',
          initialId: 'muyassar',
          options: const <TafsirOption>[
            TafsirOption(
              id: 'muyassar',
              nameAr: 'التفسير الميسر',
              installed: true,
            ),
          ],
          read: (_) => null,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('مفيش تفسير للآية دي في التفسير الميسر.'), findsOneWidget);
  });
}
