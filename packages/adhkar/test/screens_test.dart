import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart';

void main() {
  testWidgets('the section shows the book, the review line and a counter', (
    tester,
  ) async {
    final repository = AssetAdhkarRepository(
      assetKeys: const ['assets/adhkar_hisn_almuslim.json'],
    );
    final progressStore = AdhkarProgressStore(
      store: InMemoryKeyValueStore(),
      clock: () => DateTime(2026, 12, 30, 9),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdhkarScreen(
            repository: repository,
            progressStore: progressStore,
          ),
        ),
      ),
    );
    // The asset load is real I/O: let it finish before settling.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();

    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.textContaining('حصن المسلم'), findsOneWidget);
    expect(find.text(adhkarReviewLineAr), findsOneWidget);
    expect(find.textContaining('asellam/HisnElMuslim'), findsOneWidget);
    expect(find.textContaining('المؤلف'), findsNothing);
  });

  testWidgets('tapping a dhikr counts it and persists the tap', (tester) async {
    final store = InMemoryKeyValueStore();
    final progressStore = AdhkarProgressStore(
      store: store,
      clock: () => DateTime(2026, 12, 30, 9),
    );
    const dhikr = Dhikr(
      id: '01-01',
      text: 'سبحان الله وبحمده',
      count: 3,
      reference: 'مسلم',
    );
    const category = AdhkarCategory(id: '01', title: 'باب', items: [dhikr]);

    await tester.pumpWidget(
      MaterialApp(
        home: AdhkarCategoryScreen(
          category: category,
          progressStore: progressStore,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('باقي ٣'), findsOneWidget);
    await tester.tap(find.text('اذكر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('باقي ٢'), findsOneWidget);
    expect((await progressStore.load()).tapsFor(dhikr.id), 1);
  });
}
