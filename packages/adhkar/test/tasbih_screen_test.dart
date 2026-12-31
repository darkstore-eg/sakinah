import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart';

void main() {
  late InMemoryKeyValueStore values;
  late TasbihStore tasbih;
  var buzzes = 0;

  setUp(() {
    values = InMemoryKeyValueStore();
    tasbih = TasbihStore(store: values);
    buzzes = 0;
  });

  Future<void> pump(WidgetTester tester) async {
    // Tall enough for the whole screen: a short viewport would leave the
    // target chips and the reset button unbuilt and unfindable.
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TasbihScreen(
          store: tasbih,
          onHaptic: () => buzzes++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a tap counts one and buzzes once', (tester) async {
    await pump(tester);

    expect(find.text('٠'), findsOneWidget);
    await tester.tap(find.text('دوس للتسبيح'));
    await tester.pumpAndSettle();

    expect(find.text('١'), findsOneWidget);
    expect(buzzes, 1);
    expect((await tasbih.load()).count, 1);
  });

  testWidgets('the count on screen survives a restart', (tester) async {
    await pump(tester);
    await tester.tap(find.text('دوس للتسبيح'));
    await tester.pumpAndSettle();

    // A fresh screen over the same stored values: what a relaunch shows.
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester);
    expect(find.text('١'), findsOneWidget);
  });

  testWidgets('the progress line follows the target', (tester) async {
    await pump(tester);
    expect(find.textContaining('باقي ٣٣'), findsOneWidget);

    await tester.tap(find.text('بدون'));
    await tester.pumpAndSettle();
    expect(find.text('من غير عدد مستهدف'), findsOneWidget);

    await tester.tap(find.text('١٠٠'));
    await tester.pumpAndSettle();
    expect(find.textContaining('باقي ١٠٠'), findsOneWidget);
  });

  testWidgets('switching the dhikr brings that dhikr\'s own count', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('دوس للتسبيح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الحمد لله'));
    await tester.pumpAndSettle();

    expect(find.text('٠'), findsOneWidget);
    await tester.tap(find.text('دوس للتسبيح'));
    await tester.pumpAndSettle();
    expect(find.text('١'), findsOneWidget);

    await tester.tap(find.text('سبحان الله'));
    await tester.pumpAndSettle();
    expect(find.text('١'), findsOneWidget);
    expect((await tasbih.load()).dhikr, TasbihDhikr.subhanAllah);
  });

  testWidgets('reset puts the counter back to zero', (tester) async {
    await pump(tester);
    await tester.tap(find.text('دوس للتسبيح'));
    await tester.pumpAndSettle();
    expect(find.text('١'), findsOneWidget);

    await tester.tap(find.text('تصفير'));
    await tester.pumpAndSettle();
    expect(find.text('٠'), findsOneWidget);
    expect((await tasbih.load()).count, 0);
  });

  testWidgets('reaching the target says so', (tester) async {
    await pump(tester);
    await tester.tap(find.text('بدون'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٣٣'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 33; i++) {
      await tester.tap(find.textContaining('دوس للتسبيح'));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('بلغت ٣٣'), findsOneWidget);
    expect(find.text('تم ✓'), findsOneWidget);
  });
}
