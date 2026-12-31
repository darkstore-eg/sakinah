import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_quran/quran.dart';

QuranText _load() =>
    QuranText.parse(File('assets/data/quran.json').readAsStringSync());

Widget _host(Widget child) => MaterialApp(
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  testWidgets('the index lists the suras and the credit', (tester) async {
    final text = _load();
    var opened = 0;
    await tester.pumpWidget(
      _host(
        QuranIndexScreen(
          text: text,
          onOpenPage: (page, {sura}) => opened = page,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('صفحة 1'), findsWidgets);

    await tester.tap(find.text('الفاتحة'));
    expect(opened, 1);
  });

  testWidgets('searching the index shows ayah results', (tester) async {
    final text = _load();
    await tester.pumpWidget(
      _host(QuranIndexScreen(text: text, onOpenPage: (_, {sura}) {})),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'الكوثر');
    await tester.pumpAndSettle();

    expect(find.textContaining('آية 1'), findsWidgets);
  });

  testWidgets('the reader opens on the requested page and navigates', (
    tester,
  ) async {
    final text = _load();
    await tester.pumpWidget(
      _host(QuranReaderScreen(text: text, initialPage: 3)),
    );
    await tester.pump();

    expect(find.text('صفحة 3 من 604'), findsOneWidget);
    expect(find.text('البقرة'), findsWidgets);

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.text('صفحة 4 من 604'), findsOneWidget);
  });

  test('the page extension follows the build that shipped the pages', () {
    // A checkout that never ran scripts/optimize_mushaf_pages.sh keeps the
    // PNGs, and must not ask for a .webp that is not in the bundle.
    expect(const AssetMushafPages().assetFor(1), endsWith('001.png'));
    expect(const AssetMushafPages().assetFor(604), endsWith('604.png'));

    // A build that converted them reads .webp, with the same page numbering.
    const converted = AssetMushafPages(extension: '.webp');
    expect(converted.pageCount, 604);
    expect(converted.assetFor(1), endsWith('001.webp'));
    expect(converted.assetFor(42), endsWith('042.webp'));
  });
}
