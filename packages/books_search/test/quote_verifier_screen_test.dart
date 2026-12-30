import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

/// A verdict the test hands to the screen: no database, no files.
QuoteVerdict verdict({
  bool found = true,
  QuoteKind kind = QuoteKind.quran,
  String label = 'قرآن — سورة البقرة، الآية 255',
  String book = '',
  String page = '',
  String matched = '',
}) => QuoteVerdict(
  found: found,
  kind: kind,
  label: label,
  book: book,
  page: page,
  matched: matched,
);

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: sakinaTheme(), home: screen));
}

void main() {
  testWidgets('pasting a text and pressing تحقق shows where it is', (
    tester,
  ) async {
    String? asked;
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(
        onCheck: (text) {
          asked = text;
          return verdict(matched: 'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ');
        },
      ),
    );

    await tester.enterText(
      find.byType(TextField),
      'الله لا إله إلا هو الحي القيوم',
    );
    await tester.tap(find.text('تحقق'));
    await tester.pump();

    expect(asked, 'الله لا إله إلا هو الحي القيوم');
    expect(find.text('قرآن — سورة البقرة، الآية 255'), findsOneWidget);
    expect(find.text('المصحف، نص تنزيل (tanzil.net)'), findsOneWidget);
  });

  testWidgets('a text that is not in the sources says so in one line', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(
        onCheck: (_) =>
            verdict(found: false, kind: QuoteKind.none, label: kQuoteNotFound),
      ),
    );

    await tester.enterText(
      find.byType(TextField),
      'الصلاة في الجماعة أفضل من صلاة الفرد',
    );
    await tester.tap(find.text('تحقق'));
    await tester.pump();

    expect(find.text(kQuoteNotFound), findsOneWidget);
    expect(find.text('افتح الموضع'), findsNothing);
  });

  testWidgets('an empty field asks for the text instead of checking', (
    tester,
  ) async {
    var calls = 0;
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(
        onCheck: (_) {
          calls += 1;
          return verdict();
        },
      ),
    );

    await tester.tap(find.text('تحقق'));
    await tester.pump();

    expect(calls, 0);
    expect(find.text('الصق النص الأول، وبعدها اضغط تحقق.'), findsOneWidget);
  });

  testWidgets('the source button appears only when the app can open it', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(
        onCheck: (_) => verdict(
          kind: QuoteKind.hadith,
          label: 'حديث — رواه مسلم — رياض الصالحين ص232',
          book: 'رياض الصالحين',
          page: '232',
        ),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'خيركم من تعلم القرآن وعلمه',
    );
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    expect(find.text('افتح الموضع'), findsNothing);

    QuoteVerdict? opened;
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(
        onCheck: (_) => verdict(
          kind: QuoteKind.hadith,
          label: 'حديث — رواه مسلم — رياض الصالحين ص232',
          book: 'رياض الصالحين',
          page: '232',
        ),
        onOpenSource: (v) => opened = v,
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'خيركم من تعلم القرآن وعلمه',
    );
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    await tester.tap(find.text('افتح الموضع'));
    expect(opened?.book, 'رياض الصالحين');
  });

  testWidgets('a long verdict fits a small phone without overflowing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaQuoteVerifierScreen(
          onCheck: (_) => verdict(
            kind: QuoteKind.hadith,
            label: 'حديث — رواه الشافعي وغيره في مسنده — الروض المربع شرح زاد المستقنع ص473',
            book: 'الروض المربع شرح زاد المستقنع',
            page: '473',
            matched: 'وَلَا تَقْرَبُوا۟ ٱلزَّنَىٰٓ إِنَّهُۥ كَانَ فَٰحِشَةً وَسَآءَ سَبِيلًا',
          ),
          onOpenSource: (_) {},
        ),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'ولا تقربوا الزنى إنه كان فاحشة وساء سبيلا',
    );
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('افتح الموضع'), findsOneWidget);
  });

  testWidgets('the Quran credit is on the screen', (tester) async {
    await pumpScreen(
      tester,
      SakinaQuoteVerifierScreen(onCheck: (_) => verdict()),
    );
    expect(find.text('نص المصحف: مشروع تنزيل (tanzil.net)'), findsOneWidget);
  });
}
