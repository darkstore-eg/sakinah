import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

import 'fakes.dart';

void main() {
  late Directory root;
  late FakeCatalogue catalogue;
  late FakePlayer player;
  late RecitationDownloads downloads;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sakina-screens-');
    catalogue = FakeCatalogue();
    player = FakePlayer();
    downloads = RecitationDownloads(
      root: root,
      downloader: FakeDownloader(),
      catalogue: catalogue,
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> pumpSection(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RecitationsScreen(
          catalogue: catalogue,
          downloads: downloads,
          player: player,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// File work runs on the real event loop, so the fake clock a widget test
  /// pumps with has to give it a moment before the next frame is read.
  Future<void> settleDiskWork(WidgetTester tester) async {
    for (var round = 0; round < 12; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> openFirstReciter(WidgetTester tester) async {
    await pumpSection(tester);
    await tester.tap(find.text('عبد الباسط عبد الصمد'));
    await tester.pumpAndSettle();
  }

  testWidgets('the reciter list shows the eight reciters', (tester) async {
    await pumpSection(tester);

    for (final reciter in kReciters) {
      expect(find.text(reciter.nameAr), findsOneWidget);
    }
    expect(find.text('تلاوات القرآن'), findsOneWidget);
    expect(find.byIcon(Icons.headphones), findsNWidgets(8));
  });

  testWidgets('picking a reciter opens the 114 suras', (tester) async {
    await openFirstReciter(tester);

    expect(find.text('سورة الفاتحة'), findsOneWidget);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(find.byIcon(Icons.download_outlined), findsWidgets);
  });

  testWidgets('tapping a sura starts it and shows the player bar', (
    tester,
  ) async {
    await openFirstReciter(tester);

    await tester.tap(find.text('سورة الفاتحة'));
    await tester.pumpAndSettle();

    expect(find.text('بثّ من الإنترنت'), findsOneWidget);
    expect(player.loadedUrl, isNotNull);
    expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
  });

  testWidgets('the download button shows the size before downloading', (
    tester,
  ) async {
    await openFirstReciter(tester);

    await tester.tap(find.byIcon(Icons.download_outlined).first);
    await tester.pumpAndSettle();

    expect(find.text('تنزيل سورة الفاتحة'), findsOneWidget);
    expect(
      find.textContaining('حجم الملف 4.0 ك.ب'),
      findsOneWidget,
      reason: 'the reader sees what it costs before it is spent',
    );

    await tester.tap(find.text('تنزيل'));
    await tester.pump();

    // The tap hands the sura to the download store; the transfer itself is
    // covered by downloads_test, where real file work is not racing a fake
    // clock.
    expect(
      downloads.progressFor(kReciters.first.recitationCode, 1) != null ||
          downloads.isDownloaded(kReciters.first.recitationCode, 1),
      isTrue,
    );
  });

  testWidgets('a downloaded sura plays from the file', (tester) async {
    await tester.runAsync(() async {
      await downloads.load();
      await downloads.download(kReciters.first, 1);
    });
    await openFirstReciter(tester);

    await tester.tap(find.text('سورة الفاتحة'));
    await tester.pumpAndSettle();

    expect(find.text('من الملف المنزّل'), findsOneWidget);
    expect(player.loadedUrl, startsWith('file://'));
  });

  testWidgets('offline and not downloaded is a message, not a crash', (
    tester,
  ) async {
    catalogue.fail = true;
    await openFirstReciter(tester);

    await tester.tap(find.text('سورة الفاتحة'));
    await tester.pumpAndSettle();

    expect(
      find.text('مفيش نت والسورة دي مش منزّلة. نزّلها أول ما يرجع الاتصال.'),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a download removes it from the row', (tester) async {
    await tester.runAsync(() async {
      await downloads.load();
      await downloads.download(kReciters.first, 1);
    });
    await openFirstReciter(tester);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('امسح'));
    await settleDiskWork(tester);

    expect(downloads.isDownloaded(kReciters.first.recitationCode, 1), isFalse);
    expect(find.byIcon(Icons.download_outlined), findsWidgets);
  });
}
