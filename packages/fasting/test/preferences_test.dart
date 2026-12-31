import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_fasting/sakina_fasting.dart';

void main() {
  test('defaults are the reminder off and no marks', () {
    const preferences = FastingPreferences();
    expect(preferences.reminderEnabled, isFalse);
    expect(preferences.reminderMinutes, kDefaultFastingReminderMinutes);
    expect(preferences.marks, isEmpty);
  });

  test('a record survives a round trip', () {
    final preferences = const FastingPreferences(reminderEnabled: true)
        .withReminderMinutes(20 * 60)
        .withMark(DateTime(2026, 12, 31), FastingMark.makeup);
    final back = FastingPreferences.decode(preferences.encode());
    expect(back, preferences);
    expect(back.markFor(DateTime(2026, 12, 31)), FastingMark.makeup);
  });

  test('choosing "not fasting" clears the mark instead of storing it', () {
    final preferences = const FastingPreferences()
        .withMark(DateTime(2026, 12, 31), FastingMark.voluntary)
        .withMark(DateTime(2026, 12, 31), FastingMark.none);
    expect(preferences.marks, isEmpty);
  });

  test('a corrupt record gives the defaults, not an exception', () {
    expect(FastingPreferences.decode('{not json'), const FastingPreferences());
    expect(FastingPreferences.decode(null), const FastingPreferences());
    expect(FastingPreferences.decode(''), const FastingPreferences());
  });

  test('an unknown mark reads as no mark', () {
    final preferences = FastingPreferences.decode(
      '{"reminderEnabled":true,"marks":{"2026-12-31":"something-else"}}',
    );
    expect(preferences.markFor(DateTime(2026, 12, 31)), FastingMark.none);
    expect(preferences.reminderEnabled, isTrue);
  });

  test('the record keeps the last 120 days only', () {
    var preferences = const FastingPreferences();
    final start = DateTime(2026, 1, 1);
    for (var i = 0; i < 150; i++) {
      preferences = preferences.withMark(
        start.add(Duration(days: i)),
        FastingMark.voluntary,
      );
    }
    expect(preferences.marks.length, 120);
    expect(preferences.markFor(start.add(const Duration(days: 149))),
        FastingMark.voluntary);
    expect(preferences.markFor(start), FastingMark.none);
  });

  test('the hour label reads as a clock hour', () {
    expect(fastingReminderHourLabel(21 * 60, arabicDigits: false), '9 م');
    expect(fastingReminderHourLabel(20 * 60, arabicDigits: false), '8 م');
  });
}
