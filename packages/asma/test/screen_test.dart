import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_asma/sakina_asma.dart';

Widget _wrap(Widget child) => MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    );

void _tallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the grid shows the names and the source', (tester) async {
    _tallSurface(tester);
    await tester.pumpWidget(_wrap(const AsmaScreen()));
    expect(find.text('أسماء الله الحسنى'), findsOneWidget);
    expect(find.text(kAsmaNames.first.nameAr), findsOneWidget);
    expect(find.text(kAsmaNames[1].nameAr), findsOneWidget);
    // The last name is the end of the source's list, so the whole list is
    // on the screen.
    expect(find.text(kAsmaNames[98].nameAr), findsOneWidget);
    // The source card is under the grid, so the test scrolls to it the way
    // a person would.
    await tester.scrollUntilVisible(
      find.text('المصدر'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('المصدر'), findsOneWidget);
    expect(find.text(kAsmaSourceAr), findsOneWidget);
  });

  testWidgets('tapping a name opens its number, the source and the one line', (
    tester,
  ) async {
    _tallSurface(tester);
    await tester.pumpWidget(_wrap(const AsmaScreen(arabicDigits: false)));
    await tester.tap(find.text(kAsmaNames.first.nameAr));
    await tester.pumpAndSettle();
    expect(find.text('1 / 99'), findsOneWidget);
    expect(find.text(kAsmaMeaningPendingAr), findsWidgets);
    expect(find.text(kAsmaGradeAr), findsWidgets);
    expect(find.text(kAsmaSourceAr), findsWidgets);
  });
}
