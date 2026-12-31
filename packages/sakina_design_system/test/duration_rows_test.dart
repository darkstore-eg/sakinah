import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

SettingsValues valuesWith({
  String durationId = '28s',
  String? downloadNote,
}) =>
    SettingsValues(
      cityName: 'القاهرة',
      use24Hour: false,
      arabicDigits: true,
      methodLabel: 'الهيئة المصرية العامة للمساحة',
      madhabLabel: 'الجمهور (شافعي/مالكي/حنبلي)',
      themeLabel: 'داكن',
      textSizeLabel: 'كبير',
      hijriLabel: 'متقدم يوم',
      adhanToggles: [const AdhanToggle(id: 'fajr', name: 'الفجر', on: true)],
      adhanDurations: const [
        SakinaChoice(id: '10s', label: '١٠ ثواني', note: 'رنّة قصيرة'),
        SakinaChoice(id: '28s', label: '٢٨ ثانية'),
        SakinaChoice(id: 'full', label: 'الأذان كامل'),
      ],
      adhanDurationId: durationId,
      downloadNote: downloadNote,
    );

Future<void> pumpTall(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 4200);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(child);
}

void main() {
  testWidgets('the three alert durations are rows of their own', (
    tester,
  ) async {
    await pumpTall(
      tester,
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaSettingsScreen(values: valuesWith()),
      ),
    );
    expect(find.text('مدة التنبيه'), findsOneWidget);
    expect(find.text('١٠ ثواني'), findsOneWidget);
    expect(find.text('٢٨ ثانية'), findsOneWidget);
    expect(find.text('الأذان كامل'), findsOneWidget);
  });

  testWidgets('tapping a duration reports its id', (tester) async {
    String? chosen;
    await pumpTall(
      tester,
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaSettingsScreen(
          values: valuesWith(),
          onAdhanDuration: (id) => chosen = id,
        ),
      ),
    );
    await tester.tap(find.text('الأذان كامل'));
    await tester.pump();
    expect(chosen, 'full');
  });

  testWidgets('a running download says so under the rows', (tester) async {
    await pumpTall(
      tester,
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaSettingsScreen(
          values: valuesWith(downloadNote: 'جاري التنزيل… ٤٠٪'),
        ),
      ),
    );
    expect(find.text('جاري التنزيل… ٤٠٪'), findsOneWidget);
  });
}
