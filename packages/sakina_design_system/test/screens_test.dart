import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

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
    await tester.pumpWidget(
      const MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingDegrees: 136,
        ),
      ),
    );
    expect(find.textContaining('البوصلة شغّالة'), findsOneWidget);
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
            adhanAlertLabel: 'صوت واهتزاز',
            adhanToggles: const [],
          ),
        ),
      ),
    );
    expect(find.text('المدينة'), findsOneWidget);
    expect(find.byType(NotReadyBadge), findsWidgets);
  });
}
