import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_zakat/sakina_zakat.dart';

Widget _wrap(Widget child) => MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    );

/// A tall surface, so the whole form is laid out at once and the result card
/// is in the tree without scrolling the test through it.
void _tallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 6600);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the screen shows the due as the fields are filled', (
    tester,
  ) async {
    _tallSurface(tester);
    await tester.pumpWidget(_wrap(const ZakatScreen(arabicDigits: false)));
    expect(find.text('حاسبة الزكاة'), findsOneWidget);

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(7));
    // 0 cash, 2 the gold price.
    await tester.enterText(fields.at(0), '600000');
    await tester.enterText(fields.at(2), '6000');
    await tester.pump();

    expect(find.text('15,000'), findsOneWidget);
    expect(find.text('المال بلغ النصاب. الزكاة ٢٫٥٪ منه.'), findsOneWidget);
  });

  testWidgets('without a price the screen asks for it instead of guessing', (
    tester,
  ) async {
    _tallSurface(tester);
    await tester.pumpWidget(_wrap(const ZakatScreen(arabicDigits: false)));
    await tester.enterText(find.byType(TextField).at(0), '900000');
    await tester.pump();
    expect(
      find.text('اكتب سعر جرام الذهب عيار ٢٤ عشان النصاب يتحسب.'),
      findsOneWidget,
    );
  });

  testWidgets('the disclaimer is on the screen', (tester) async {
    _tallSurface(tester);
    await tester.pumpWidget(_wrap(const ZakatScreen()));
    expect(find.text(kZakatDisclaimerAr), findsOneWidget);
  });
}
