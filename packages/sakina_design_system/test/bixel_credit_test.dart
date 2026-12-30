import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

void main() {
  testWidgets('credits the studio and names it', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: BixelCredit(onOpenSite: () => opened++),
          ),
        ),
      ),
    );
    expect(find.text('من تطوير بكسل · Bixel'), findsOneWidget);
    expect(find.text('مزيد من التطبيقات'), findsOneWidget);
    expect(find.text('bixel-studio.pages.dev'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('مزيد من التطبيقات'));
    expect(opened, 1);
  });

  testWidgets('without an opener the row is badged, not a dead tap', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: const BixelCredit(),
          ),
        ),
      ),
    );
    expect(find.byType(NotReadyBadge), findsOneWidget);
    await tester.tap(find.text('مزيد من التطبيقات'));
    expect(find.byType(NotReadyBadge), findsOneWidget);
  });

  testWidgets('the credit is at the bottom of settings and opens the site', (
    tester,
  ) async {
    var opened = 0;
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaSettingsScreen(
          values: const SettingsValues(
            cityName: 'القاهرة',
            use24Hour: false,
            arabicDigits: true,
            methodLabel: 'الهيئة المصرية العامة للمساحة',
            madhabLabel: 'الجمهور (شافعي/مالكي/حنبلي)',
            themeLabel: 'حسب النظام',
            textSizeLabel: 'عادي',
            hijriLabel: 'بدون تعديل',
          ),
          onOpenBixel: () => opened++,
        ),
      ),
    );
    expect(find.text('من تطوير بكسل · Bixel'), findsOneWidget);
    await tester.tap(find.text('مزيد من التطبيقات'));
    expect(opened, 1);
  });
}
