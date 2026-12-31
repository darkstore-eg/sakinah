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

/// Lets the needle's chase finish: it is a first-order lag, so it closes on
/// the target over a few hundred milliseconds rather than in one step.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The angle the dial is drawing the needle at, read off the painter.
double? _needle(WidgetTester tester) {
  for (final paint
      in tester.widgetList<CustomPaint>(find.byType(CustomPaint))) {
    final painter = paint.painter;
    if (painter == null) continue;
    if (painter.runtimeType.toString() != '_CompassPainter') continue;
    final angles = (painter as dynamic).angles;
    return (angles as ({double kaaba, double? needle})).needle;
  }
  fail('the qibla dial is not on screen');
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

  testWidgets('the needle glides to a new heading instead of jumping', (
    tester,
  ) async {
    _portrait(tester);
    final heading = ValueNotifier<double?>(100);
    addTearDown(heading.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingListenable: heading,
        ),
      ),
    );
    expect(_needle(tester), closeTo(100, 0.01));

    heading.value = 130;
    await tester.pump();
    // One frame in, the needle has barely left where it was: no jump.
    expect(_needle(tester), closeTo(100, 1.5));
    await tester.pump(const Duration(milliseconds: 90));
    final halfway = _needle(tester)!;
    expect(halfway, greaterThan(101));
    expect(halfway, lessThan(129));
    await _settle(tester);
    expect(_needle(tester), closeTo(130, 0.01));
  });

  testWidgets('the needle lands on the Kaaba mark and holds it', (
    tester,
  ) async {
    _portrait(tester);
    final heading = ValueNotifier<double?>(100);
    addTearDown(heading.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingListenable: heading,
          alignmentToleranceDegrees: 2,
        ),
      ),
    );
    // Close enough: the needle goes to the mark itself, not to 135.
    heading.value = 135;
    await tester.pump();
    await _settle(tester);
    expect(_needle(tester), closeTo(136.1, 0.01));
    expect(find.text('أنت على القبلة.'), findsOneWidget);

    // Off the mark, but not by 3°: it stays where it is.
    heading.value = 139;
    await tester.pump();
    await _settle(tester);
    expect(_needle(tester), closeTo(136.1, 0.01));

    // Clearly off it: it follows again.
    heading.value = 150;
    await tester.pump();
    await _settle(tester);
    expect(_needle(tester), closeTo(150, 0.01));
  });

  testWidgets('a reading that stops arriving leaves no needle behind', (
    tester,
  ) async {
    _portrait(tester);
    final heading = ValueNotifier<double?>(100);
    addTearDown(heading.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SakinaQiblaScreen(
          qiblaBearingDegrees: 136.1,
          compassStatus: CompassStatus.ready,
          headingListenable: heading,
        ),
      ),
    );
    expect(_needle(tester), isNotNull);
    heading.value = null;
    await tester.pump();
    await _settle(tester);
    expect(_needle(tester), isNull);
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
