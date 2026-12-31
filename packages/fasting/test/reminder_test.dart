import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_fasting/sakina_fasting.dart';

void main() {
  const planner = FastingReminderPlanner();

  test('no reminder while the switch is off', () {
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 12),
      preferences: const FastingPreferences(),
    );
    expect(plan, isEmpty);
  });

  test('the eve of a Monday carries a Monday reminder', () {
    // 2026-12-28 is a Monday, so the reminder is Sunday the 27th at 21:00.
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 12),
      preferences: const FastingPreferences(reminderEnabled: true),
    );
    final monday = plan.firstWhere(
      (reminder) => reminder.titleAr == 'بكرة الاثنين',
    );
    expect(monday.when, DateTime(2026, 12, 27, 21));
    expect(monday.bodyAr, contains('صيام الاثنين'));
    expect(monday.bodyAr, contains('النية قبل الفجر'));
  });

  test('ids start at 6100 and never repeat', () {
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 12),
      preferences: const FastingPreferences(reminderEnabled: true),
    );
    expect(plan, isNotEmpty);
    expect(plan.first.id, 6100);
    expect(plan.map((reminder) => reminder.id).toSet().length, plan.length);
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].id, plan[i - 1].id + 1);
    }
  });

  test('a reminder whose hour already passed is not scheduled', () {
    // Sunday 22:00: tonight's 21:00 reminder is gone, and a notification in
    // the past would fire the moment the schedule is written.
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 22),
      preferences: const FastingPreferences(reminderEnabled: true),
    );
    expect(
      plan.where((reminder) => reminder.when == DateTime(2026, 12, 27, 21)),
      isEmpty,
    );
    for (final reminder in plan) {
      expect(reminder.when.isAfter(DateTime(2026, 12, 27, 22)), isTrue);
    }
  });

  test('the chosen hour moves the reminder', () {
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 12),
      preferences: const FastingPreferences(
        reminderEnabled: true,
        reminderMinutes: 20 * 60,
      ),
    );
    expect(plan.first.when, DateTime(2026, 12, 27, 20));
  });

  test('the window holds several weeks of reminders', () {
    final plan = planner.plan(
      now: DateTime(2026, 12, 27, 12),
      preferences: const FastingPreferences(reminderEnabled: true),
    );
    expect(plan.length, greaterThan(4));
  });
}
