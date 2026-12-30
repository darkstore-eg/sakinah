import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

/// The qibla screen reads the phone's top edge, so it wants a portrait
/// surface: the test binding's default 800x600 is landscape.
void _portrait(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('home renders the prayers/nextPrayer passed in, no SAMPLE', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaHomeScreen(
          prayers: [
            PrayerEntry('الفجر', '05:18'),
            PrayerEntry('العصر', '14:46', isNext: true),
          ],
          nextPrayer: 'العصر',
          nextPrayerTime: '14:46',
          cityName: 'القاهرة',
          hijriLabel: '21 رجب 1448 هـ',
        ),
      ),
    );
    expect(find.text('05:18'), findsOneWidget);
    expect(find.text('14:46'), findsWidgets);
    expect(find.textContaining('القاهرة'), findsOneWidget);
    expect(find.byType(SampleBadge), findsNothing);
  });

  testWidgets('qibla renders qiblaBearingDegrees passed in, no SAMPLE', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SakinaQiblaScreen(qiblaBearingDegrees: 136.1)),
    );
    expect(find.text('زاوية القبلة من الشمال: ١٣٦°'), findsOneWidget);
    expect(find.byType(SampleBadge), findsNothing);
  });

  testWidgets('qibla follows the live heading when the compass works', (
    tester,
  ) async {
    _portrait(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 100,
        ),
      ),
    );
    expect(find.textContaining('لفّ الموبايل'), findsOneWidget);
  });

  testWidgets('qibla says you are on it when the needle lands on the Kaaba', (
    tester,
  ) async {
    _portrait(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 136,
        ),
      ),
    );
    expect(find.text('أنت على القبلة.'), findsOneWidget);
  });

  testWidgets('a degree off is not on it, a few degrees is', (tester) async {
    _portrait(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 120,
        ),
      ),
    );
    expect(find.text('أنت على القبلة.'), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 140,
        ),
      ),
    );
    expect(find.text('أنت على القبلة.'), findsOneWidget);
  });

  testWidgets('the needle is not drawn from an untrusted reading', (
    tester,
  ) async {
    _portrait(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.unreliable,
          headingDegrees: 136,
        ),
      ),
    );
    // A heading that would read as "on the qibla" is not shown as one when
    // the compass itself says the reading is not a direction.
    expect(find.text('أنت على القبلة.'), findsNothing);
    expect(find.textContaining('مش موثوقة'), findsOneWidget);
  });

  testWidgets('landscape asks for portrait instead of a quarter-turn needle', (
    tester,
  ) async {
    // Still wider than it is tall (800x600 logical), but tall enough that
    // the lazy ListView builds the card under the dial.
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 136,
        ),
      ),
    );
    expect(find.textContaining('لفّ الموبايل طولي'), findsOneWidget);
    expect(find.text('أنت على القبلة.'), findsNothing);
  });

  testWidgets('qibla says the sensor is missing instead of freezing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(qiblaBearingDegrees: 136.1),
      ),
    );
    expect(find.textContaining('مفيش حساس بوصلة'), findsOneWidget);
  });

  testWidgets('settings with no callbacks marks every row as not ready', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SakinaSettingsScreen(
          values: SettingsValues(
            cityName: 'القاهرة',
            use24Hour: false,
            arabicDigits: true,
            methodLabel: 'الهيئة المصرية العامة للمساحة',
            madhabLabel: 'الجمهور',
            themeLabel: 'حسب النظام',
            textSizeLabel: 'عادي',
            hijriLabel: 'بدون تعديل',
            adhanToggles: const [],
          ),
        ),
      ),
    );
    expect(find.text('المدينة'), findsOneWidget);
    expect(find.byType(NotReadyBadge), findsWidgets);
  });
}
