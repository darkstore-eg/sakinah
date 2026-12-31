import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

const durations = [
  SakinaChoice(id: '10s', label: '١٠ ثواني', note: 'رنّة قصيرة'),
  SakinaChoice(id: '28s', label: '٢٨ ثانية'),
  SakinaChoice(id: 'full', label: 'الأذان كامل'),
];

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
      adhanToggles: const [AdhanToggle(id: 'fajr', name: 'الفجر', on: true)],
      adhanDurations: durations,
      adhanDurationId: durationId,
      downloadNote: downloadNote,
    );

Widget soundScreen({
  String durationId = '28s',
  String? downloadNote,
  void Function(String id)? onDuration,
}) =>
    MaterialApp(
      theme: sakinaTheme(),
      home: SakinaAdhanSoundScreen(
        sounds: const [],
        soundId: null,
        durations: durations,
        durationId: durationId,
        downloadNote: downloadNote,
        onDuration: onDuration,
      ),
    );

void main() {
  // The durations live on the sound screen now: settings carries one row
  // naming the sound in use, and everything about it opens from there.
  testWidgets('the three alert durations are rows of their own', (
    tester,
  ) async {
    await tester.pumpWidget(soundScreen());
    await tester.pumpAndSettle();
    expect(find.text('مدة التنبيه'), findsOneWidget);
    expect(find.text('١٠ ثواني'), findsOneWidget);
    expect(find.text('٢٨ ثانية'), findsOneWidget);
    expect(find.text('الأذان كامل'), findsOneWidget);
  });

  testWidgets('tapping a duration reports its id', (tester) async {
    String? chosen;
    await tester.pumpWidget(
      soundScreen(onDuration: (id) => chosen = id),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأذان كامل'));
    await tester.pump();
    expect(chosen, 'full');
  });

  testWidgets('a running download says so under the rows', (tester) async {
    await tester.pumpWidget(
      soundScreen(downloadNote: 'جاري التنزيل… ٤٠٪'),
    );
    await tester.pumpAndSettle();
    expect(find.text('جاري التنزيل… ٤٠٪'), findsOneWidget);
  });

  testWidgets('settings names the sound in use and opens the screen', (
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
          values: valuesWith(),
          onOpenAdhanSound: () => opened++,
        ),
      ),
    );
    // One row, not the list: the durations are no longer on this page.
    expect(find.text('صوت الأذان'), findsOneWidget);
    expect(find.text('٢٨ ثانية'), findsOneWidget);
    expect(find.text('الأذان كامل'), findsNothing);
    await tester.tap(find.text('صوت الأذان'));
    await tester.pump();
    expect(opened, 1);
  });
}
