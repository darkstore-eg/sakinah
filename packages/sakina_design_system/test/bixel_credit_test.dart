import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

void main() {
  testWidgets('credits the studio and names it', (tester) async {
    var opened = 0;
    var facebook = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: BixelCredit(
              onOpenSite: () => opened++,
              onOpenFacebook: () => facebook++,
            ),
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

    // The studio's page, one row below the apps.
    expect(find.text('تابعنا على فيسبوك'), findsOneWidget);
    await tester.tap(find.text('تابعنا على فيسبوك'));
    expect(facebook, 1);
  });

  testWidgets(
      'without an opener the row still taps, and says why nothing '
      'opened', (tester) async {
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
    // The link works; only the phone may have nothing to open it with. No
    // "coming soon" badge on a working row.
    expect(find.byType(NotReadyBadge), findsNothing);
    expect(find.byIcon(Icons.chevron_left), findsNWidgets(2));

    await tester.tap(find.text('مزيد من التطبيقات'));
    await tester.pumpAndSettle();
    expect(find.text('مش لاقي تطبيق يفتح الرابط'), findsOneWidget);

    await tester.tap(find.text('تابعنا على فيسبوك'));
    await tester.pumpAndSettle();
    expect(find.text('مش لاقي تطبيق يفتح الرابط'), findsOneWidget);
  });

  testWidgets('the credit is at the bottom of settings and opens the site', (
    tester,
  ) async {
    var opened = 0;
    var facebook = 0;
    tester.view.physicalSize = const Size(1200, 6000);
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
          onOpenFacebook: () => facebook++,
        ),
      ),
    );
    expect(find.text('من تطوير بكسل · Bixel'), findsOneWidget);
    await tester.tap(find.text('مزيد من التطبيقات'));
    expect(opened, 1);
    await tester.tap(find.text('تابعنا على فيسبوك'));
    expect(facebook, 1);
  });

  testWidgets('the Facebook row opens the studio page, not the site', (
    tester,
  ) async {
    // The two rows carry two different addresses; the constants are the only
    // place they are written.
    expect(kBixelFacebookUrl, contains('facebook.com'));
    expect(kBixelFacebookUrl, contains('61598308679418'));
    expect(kBixelUrl, isNot(kBixelFacebookUrl));
  });
}
