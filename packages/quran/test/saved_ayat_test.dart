import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_quran/quran.dart';

QuranText _load() =>
    QuranText.parse(File('assets/data/quran.json').readAsStringSync());

Widget _host(Widget child) => MaterialApp(
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

/// A store that refuses every call, the way a device with no writable
/// storage behaves.
final class _FailingStore implements SavedAyahStore {
  @override
  Future<List<String>> load() async => throw StateError('no storage');

  @override
  Future<void> save(List<String> refs) async => throw StateError('no storage');
}

void main() {
  group('ayah references', () {
    test('a saved ayah round-trips through its stored form', () {
      final text = _load();
      final ayah = text.ayahAt(2, 255)!;
      expect(ayahRef(ayah), '2:255');
      final parsed = parseAyahRef('2:255')!;
      expect(parsed.sura, 2);
      expect(parsed.number, 255);
      expect(text.ayahAt(parsed.sura, parsed.number), same(ayah));
    });

    test('a string that is not a reference is not one', () {
      for (final raw in [
        '',
        '2',
        '2:',
        ':255',
        'x:y',
        '0:1',
        '2:-3',
        '2:3:4',
      ]) {
        expect(parseAyahRef(raw), isNull, reason: '"$raw"');
      }
    });

    test('a reference the shipped text does not hold resolves to null', () {
      final text = _load();
      expect(text.ayahAt(2, 999), isNull);
      expect(text.ayahAt(115, 1), isNull);
    });
  });

  group('the saved list', () {
    test('saves newest first, survives a reload, and removes again', () async {
      final text = _load();
      final store = MemorySavedAyahStore();
      final saved = SavedAyat(store: store, text: text);
      await saved.load();
      expect(saved.loaded, isTrue);
      expect(saved.ayat, isEmpty);

      final fatiha = text.ayahAt(1, 1)!;
      final kursi = text.ayahAt(2, 255)!;
      expect(await saved.toggle(fatiha), isTrue);
      expect(await saved.toggle(kursi), isTrue);
      expect(saved.ayat.map((ayah) => ayah.reference), ['2:255', '1:1']);
      expect(saved.contains(kursi), isTrue);
      expect(saved.contains(fatiha), isTrue);

      final again = SavedAyat(store: store, text: text);
      await again.load();
      expect(again.refs, ['2:255', '1:1']);

      expect(await saved.toggle(kursi), isFalse);
      expect(saved.refs, ['1:1']);
      expect(saved.contains(kursi), isFalse);
    });

    test(
      'a reference the text cannot resolve is dropped, not shown blank',
      () async {
        final text = _load();
        final saved = SavedAyat(
          store: MemorySavedAyahStore(['2:255', '9:200', 'nonsense']),
          text: text,
        );
        await saved.load();
        expect(saved.refs.length, 3);
        expect(saved.ayat.map((ayah) => ayah.reference), ['2:255']);
      },
    );

    test('a store that fails leaves the list exactly as it was', () async {
      final text = _load();
      final saved = SavedAyat(store: _FailingStore(), text: text);
      await saved.load();
      expect(saved.loaded, isTrue);
      expect(saved.ayat, isEmpty);
      expect(await saved.toggle(text.ayahAt(1, 1)!), isNull);
      expect(saved.ayat, isEmpty);
    });
  });

  testWidgets('the reader saves an ayah from the line sheet', (tester) async {
    final text = _load();
    final saved = SavedAyat(store: MemorySavedAyahStore(), text: text);
    await saved.load();
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _host(QuranReaderScreen(text: text, initialPage: 1, saved: saved)),
    );
    await tester.pump();

    // Tapping the page opens the sheet for the ayah under the tap.
    await tester.tap(find.byType(GestureDetector).first);
    await tester.pumpAndSettle();

    expect(find.text('احفظ الآية'), findsWidgets);
    await tester.tap(find.text('احفظ الآية').first);
    await tester.pumpAndSettle();

    expect(saved.count, 1);
    expect(find.text('محفوظة'), findsWidgets);
  });

  testWidgets('the saved list opens the page of a saved ayah', (tester) async {
    final text = _load();
    final saved = SavedAyat(store: MemorySavedAyahStore(['2:255']), text: text);
    await saved.load();
    int? opened;
    await tester.pumpWidget(
      _host(
        SavedAyatScreen(
          text: text,
          saved: saved,
          onOpenPage: (page, {sura}) => opened = page,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('آية 255'), findsOneWidget);
    await tester.tap(find.textContaining('آية 255'));
    expect(opened, text.ayahAt(2, 255)!.page);
  });

  testWidgets('an empty saved list says how to fill it', (tester) async {
    final text = _load();
    final saved = SavedAyat(store: MemorySavedAyahStore(), text: text);
    await saved.load();
    await tester.pumpWidget(
      _host(
        SavedAyatScreen(text: text, saved: saved, onOpenPage: (_, {sura}) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('مفيش آيات محفوظة'), findsOneWidget);
  });
}
