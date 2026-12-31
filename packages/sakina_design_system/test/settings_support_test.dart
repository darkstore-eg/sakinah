import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

SettingsValues valuesWith({
  String methodLabel = 'الهيئة المصرية العامة للمساحة',
  bool fajrOn = true,
}) =>
    SettingsValues(
      cityName: 'القاهرة',
      use24Hour: false,
      arabicDigits: true,
      methodLabel: methodLabel,
      madhabLabel: 'الجمهور (شافعي/مالكي/حنبلي)',
      themeLabel: 'داكن',
      textSizeLabel: 'كبير',
      hijriLabel: 'متقدم يوم',
      adhanToggles: [
        AdhanToggle(id: 'fajr', name: 'الفجر', on: fajrOn),
        const AdhanToggle(id: 'dhuhr', name: 'الظهر', on: false),
      ],
    );

/// The settings and support screens are long lists: give the test a tall
/// surface so every row is built instead of scrolling a lazy ListView.
Future<void> pumpTall(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 4200);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(child);
}

void main() {
  group('settings screen', () {
    testWidgets('shows the values it is given, one row per setting', (
      tester,
    ) async {
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(values: valuesWith()),
        ),
      );
      expect(find.text('القاهرة'), findsOneWidget);
      expect(find.text('الهيئة المصرية العامة للمساحة'), findsOneWidget);
      expect(find.text('الجمهور (شافعي/مالكي/حنبلي)'), findsOneWidget);
      expect(find.text('داكن'), findsOneWidget);
      expect(find.text('كبير'), findsOneWidget);
      expect(find.text('متقدم يوم'), findsOneWidget);
      expect(find.text('١٢ ساعة (ص/م)'), findsOneWidget);
      expect(find.text('عربي ٠١٢٣'), findsOneWidget);
    });

    testWidgets('every row with a handler is a real control, not a badge', (
      tester,
    ) async {
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: valuesWith(),
            onFieldTap: (_) {},
            onClockToggle: () {},
            onDigitsToggle: () {},
            onAdhanToggle: (id, on) {},
            onOpenSupport: () {},
            onOpenBixel: () {},
            onOpenFacebook: () {},
          ),
        ),
      );
      // The "not ready" badge is gone from every row: the only one left
      // is the notification summary marker, and notifications are on.
      expect(find.byType(NotReadyBadge), findsNothing);
      expect(find.text('ساعدنا على النشر'), findsOneWidget);
    });

    testWidgets('tapping a row reports the field it belongs to',
        (tester) async {
      final tapped = <SettingsField>[];
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: valuesWith(),
            onFieldTap: tapped.add,
          ),
        ),
      );
      await tester.tap(find.text('طريقة الحساب'));
      await tester.tap(find.text('المذهب (العصر)'));
      await tester.tap(find.text('المظهر'));
      await tester.tap(find.text('حجم الخط'));
      await tester.tap(find.text('التاريخ الهجري'));
      expect(tapped, [
        SettingsField.method,
        SettingsField.madhab,
        SettingsField.theme,
        SettingsField.textSize,
        SettingsField.hijriAdjustment,
      ]);
    });

    testWidgets('a prayer switch reports its id and new state', (tester) async {
      final changes = <String, bool>{};
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: valuesWith(fajrOn: false),
            onAdhanToggle: (id, on) => changes[id] = on,
          ),
        ),
      );
      await tester.tap(find.byType(SwitchListTile).first);
      await tester.pumpAndSettle();
      expect(changes, {'fajr': true});
    });

    testWidgets('the adhan note is shown when the app has one to give', (
      tester,
    ) async {
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: SettingsValues(
              cityName: 'القاهرة',
              use24Hour: false,
              arabicDigits: true,
              methodLabel: 'م',
              madhabLabel: 'م',
              themeLabel: 'م',
              textSizeLabel: 'م',
              hijriLabel: 'م',
              adhanToggles: const [
                AdhanToggle(id: 'fajr', name: 'الفجر', on: true),
              ],
              adhanNote: 'الإشعارات محتاجة إذن من إعدادات النظام',
            ),
          ),
        ),
      );
      expect(
        find.text('الإشعارات محتاجة إذن من إعدادات النظام'),
        findsOneWidget,
      );
    });

    testWidgets('the notifications section says what is blocked and can try', (
      tester,
    ) async {
      var tested = 0;
      String? picked;
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: SettingsValues(
              cityName: 'القاهرة',
              use24Hour: false,
              arabicDigits: true,
              methodLabel: 'م',
              madhabLabel: 'م',
              themeLabel: 'م',
              textSizeLabel: 'م',
              hijriLabel: 'م',
              adhanToggles: const [
                AdhanToggle(id: 'fajr', name: 'الفجر', on: true),
              ],
              notificationsAllowed: false,
              exactAlarmsAllowed: true,
              adhanSounds: const [
                SakinaChoice(id: 'chime', label: 'تنبيه قصير'),
                SakinaChoice(id: 'silent', label: 'صامت'),
              ],
              adhanSoundId: 'chime',
            ),
            onTestAdhan: () => tested++,
            onAdhanSound: (id) => picked = id,
          ),
        ),
      );
      expect(find.text('مقفول'), findsOneWidget);
      expect(find.text('مسموح'), findsOneWidget);
      await tester.tap(find.text('جرّب إشعار الآن'));
      expect(tested, 1);
      await tester.tap(find.text('صامت'));
      await tester.pumpAndSettle();
      expect(picked, 'silent');
    });

    testWidgets('the user can record or import a sound, and is told why not', (
      tester,
    ) async {
      var recorded = 0;
      var imported = 0;
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSettingsScreen(
            values: SettingsValues(
              cityName: 'القاهرة',
              use24Hour: false,
              arabicDigits: true,
              methodLabel: 'م',
              madhabLabel: 'م',
              themeLabel: 'م',
              textSizeLabel: 'م',
              hijriLabel: 'م',
              adhanToggles: const [
                AdhanToggle(id: 'fajr', name: 'الفجر', on: true),
              ],
              customSoundLabel: 'تسجيلي ١',
              importError: 'الملف ٣٠ ميجا، والحد الأقصى ٢٠ ميجا.',
            ),
            onRecordAdhan: () => recorded++,
            onImportAdhan: () => imported++,
          ),
        ),
      );
      expect(find.text('سجّل أذانك'), findsOneWidget);
      expect(find.textContaining('تسجيلي ١'), findsWidgets);
      expect(find.textContaining('٢٠ ميجا'), findsWidgets);
      // «افتح» appears on the permission rows too; the recording row is the
      // last one that uses it.
      await tester.tap(find.widgetWithText(TextButton, 'افتح').last);
      await tester.tap(find.text('اختار'));
      expect(recorded, 1);
      expect(imported, 1);
    });
  });

  group('choice screen', () {
    testWidgets('lists the options, marks the current one, pops with a pick', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: sakinaTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SakinaChoiceScreen(
                      title: 'طريقة الحساب',
                      selectedId: 'karachi',
                      options: const [
                        SakinaChoice(id: 'egyptian', label: 'الهيئة المصرية'),
                        SakinaChoice(id: 'karachi', label: 'كراتشي'),
                      ],
                      onSelect: (id) => picked = id,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('كراتشي'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      await tester.tap(find.text('الهيئة المصرية'));
      await tester.pumpAndSettle();
      expect(picked, 'egyptian');
      expect(find.text('كراتشي'), findsNothing, reason: 'popped back');
    });
  });

  group('support screen', () {
    testWidgets('shows the support address, share and the empty slot', (
      tester,
    ) async {
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSupportScreen(
            email: 'sakina.app.su@gmail.com',
            onContact: () {},
            onShare: () {},
          ),
        ),
      );
      expect(find.text('ساعدنا على النشر'), findsOneWidget);
      expect(find.text('تواصل مع المطور'), findsOneWidget);
      expect(find.text('sakina.app.su@gmail.com'), findsOneWidget);
      expect(find.text('شارك التطبيق'), findsOneWidget);
      expect(find.text('قيّم التطبيق'), findsNothing,
          reason: 'the app is not on Play, so there is nothing to rate');
      // The money slot is present and clearly marked as empty.
      expect(find.byKey(SakinaSupportScreen.emptySlotKey), findsOneWidget);
      expect(find.byType(NotReadyBadge), findsWidgets);
    });

    testWidgets('the three actions call back', (tester) async {
      var contact = 0, share = 0;
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: SakinaSupportScreen(
            email: 'sakina.app.su@gmail.com',
            onContact: () => contact++,
            onShare: () => share++,
          ),
        ),
      );
      await tester.tap(find.text('sakina.app.su@gmail.com'));
      await tester.tap(find.text('شارك التطبيق'));
      expect((contact, share), (1, 1));
    });

    testWidgets('no phone number is shown anywhere on the screen', (
      tester,
    ) async {
      await pumpTall(
        tester,
        MaterialApp(
          theme: sakinaTheme(),
          home: const SakinaSupportScreen(email: 'sakina.app.su@gmail.com'),
        ),
      );
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join(' ');
      expect(RegExp(r'0\d{9,}|01\d{9}|\+\d{10,}').hasMatch(texts), isFalse);
    });
  });

  group('palette', () {
    test('the dark theme carries the dark palette, the light one the light',
        () {
      final light = sakinaTheme().extension<SakinaPalette>();
      final dark =
          sakinaTheme(brightness: Brightness.dark).extension<SakinaPalette>();
      expect(light, same(SakinaPalette.light));
      expect(dark, same(SakinaPalette.dark));
      expect(dark!.ink, isNot(light!.ink));
      expect(dark.sand, isNot(light.sand));
    });
  });
}
