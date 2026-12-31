import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhan/sakina_adhan.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

const cairo = City(
  id: 'cairo',
  nameAr: 'القاهرة',
  nameEn: 'Cairo',
  governorateAr: 'القاهرة',
  lat: 30.0444,
  lng: 31.2357,
  timezoneId: 'Africa/Cairo',
  source: 'test',
  reviewed: true,
);

const configKey = 'egyptian_general_authority_of_survey';

void main() {
  final now = DateTime(2026, 7, 1, 0, 1);

  List<AdhkarReminderOccurrence> plan({
    AdhkarReminderPreferences preferences = const AdhkarReminderPreferences(
      morning: AdhkarReminderSetting(enabled: true),
      evening: AdhkarReminderSetting(enabled: true),
    ),
    DateTime? at,
  }) =>
      const AdhkarReminderPlanner().plan(
        city: cairo,
        configKey: configKey,
        now: at ?? now,
        preferences: preferences,
        offsetMinutesFor: (date, timezoneId) => 180,
      );

  test('nothing is planned while both reminders are off', () {
    expect(plan(preferences: const AdhkarReminderPreferences()), isEmpty);
  });

  test('by default each reminder is an hour after its prayer', () {
    final occurrences = plan();
    // Two reminders a day for a week.
    expect(occurrences, hasLength(14));

    final morning = occurrences.firstWhere(
      (o) => o.kind == AdhkarReminderKind.morning,
    );
    final evening = occurrences.firstWhere(
      (o) => o.kind == AdhkarReminderKind.evening,
    );
    // Cairo, 1 July 2026, Egyptian method: Fajr 04:12, Asr 16:35 (EEST).
    expect(morning.when.hour * 60 + morning.when.minute, 252 + 60);
    expect(evening.when.hour * 60 + evening.when.minute, 995 + 60);
  });

  test('a chosen time wins over the prayer, for that reminder only', () {
    final occurrences = plan(
      preferences: const AdhkarReminderPreferences(
        morning: AdhkarReminderSetting(enabled: true, customMinutes: 7 * 60),
        evening: AdhkarReminderSetting(enabled: true),
      ),
    );
    final morning = occurrences.firstWhere(
      (o) => o.kind == AdhkarReminderKind.morning,
    );
    final evening = occurrences.firstWhere(
      (o) => o.kind == AdhkarReminderKind.evening,
    );
    expect(morning.when.hour, 7);
    expect(morning.when.minute, 0);
    expect(evening.when.hour, 17);
  });

  test('only the reminder that is on gets a notification', () {
    final occurrences = plan(
      preferences: const AdhkarReminderPreferences(
        morning: AdhkarReminderSetting(enabled: true),
      ),
    );
    expect(occurrences, hasLength(7));
    expect(
      occurrences.every((o) => o.kind == AdhkarReminderKind.morning),
      isTrue,
    );
  });

  test('never plans a moment that has already passed', () {
    final lateEvening = DateTime(2026, 7, 1, 23, 30);
    final occurrences = plan(at: lateEvening);
    // Today is over, so the week starts tomorrow: still two a day, none of
    // them in the past.
    expect(occurrences, hasLength(12));
    for (final occurrence in occurrences) {
      expect(occurrence.when.isAfter(lateEvening), isTrue);
    }
  });

  test('every planned reminder has its own notification id', () {
    final ids = plan().map((o) => o.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('the payload names the reminder, and nothing else does', () {
    final morning = plan().firstWhere(
      (o) => o.kind == AdhkarReminderKind.morning,
    );
    expect(morning.payload, 'adhkar:morning');
    expect(
      AdhkarReminderOccurrence.kindFromPayload(morning.payload),
      AdhkarReminderKind.morning,
    );
    expect(
      AdhkarReminderOccurrence.kindFromPayload('adhkar:evening'),
      AdhkarReminderKind.evening,
    );
    // An adhan alert, the test notification, or nothing at all: not ours.
    expect(AdhkarReminderOccurrence.kindFromPayload('2026-07-01+fajr+cairo'),
        isNull);
    expect(AdhkarReminderOccurrence.kindFromPayload('test'), isNull);
    expect(AdhkarReminderOccurrence.kindFromPayload(null), isNull);
  });

  group('the schedule', () {
    late RecordingGateway gateway;
    late InMemoryKeyValueStore store;
    late AdhkarReminderStore preferencesStore;
    late DateTime clock;

    AdhkarReminderScheduler buildScheduler() => AdhkarReminderScheduler(
          gateway: gateway,
          preferencesStore: preferencesStore,
          store: store,
          clock: () => clock,
          offsetMinutesFor: (date, timezoneId) => 180,
        );

    setUp(() {
      gateway = RecordingGateway();
      store = InMemoryKeyValueStore();
      preferencesStore = AdhkarReminderStore(store: store);
      clock = now;
    });

    test('switching one on schedules it and saves the choice', () async {
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: buildScheduler(),
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.morning,
        true,
        city: cairo,
        configKey: configKey,
      );

      expect(gateway.reminders, hasLength(7));
      expect(gateway.lastReminderExact, isTrue);
      // Saved, so a restart still has it.
      expect(
        (await AdhkarReminderStore(store: store).load()).morning.enabled,
        isTrue,
      );
    });

    test('switching it off cancels what was scheduled', () async {
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: buildScheduler(),
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.evening,
        true,
        city: cairo,
        configKey: configKey,
      );
      expect(gateway.reminders, isNotEmpty);

      await controller.setEnabled(
        AdhkarReminderKind.evening,
        false,
        city: cairo,
        configKey: configKey,
      );
      expect(gateway.reminders, isEmpty);
    });

    test('a refused permission schedules nothing and says so', () async {
      gateway.allowed = false;
      gateway.grantOnRequest = false;
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: buildScheduler(),
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.morning,
        true,
        city: cairo,
        configKey: configKey,
      );

      expect(controller.lastResult?.isBlockedByPermission, isTrue);
      expect(gateway.reminders, isEmpty);
      // The choice is still saved: the app tries again once it is allowed.
      expect(controller.preferences.morning.enabled, isTrue);
    });

    test('a second sync with nothing changed does no work', () async {
      final scheduler = buildScheduler();
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: scheduler,
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.morning,
        true,
        city: cairo,
        configKey: configKey,
      );
      final scheduled = gateway.reminders.length;

      final result = await scheduler.sync(city: cairo, configKey: configKey);
      expect(result.reason, 'fresh');
      expect(gateway.reminders, hasLength(scheduled));
    });

    test('changing the time reschedules instead of trusting the old plan',
        () async {
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: buildScheduler(),
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.morning,
        true,
        city: cairo,
        configKey: configKey,
      );
      await controller.setTime(
        AdhkarReminderKind.morning,
        8 * 60 + 30,
        city: cairo,
        configKey: configKey,
      );

      expect(gateway.reminders, hasLength(7));
      expect(gateway.reminders.every((r) => r.when.hour == 8), isTrue);
      expect(gateway.reminders.every((r) => r.when.minute == 30), isTrue);
    });

    test('the row label comes from today\'s prayer, or the chosen time',
        () async {
      final controller = AdhkarReminderController(
        preferencesStore: preferencesStore,
        scheduler: buildScheduler(),
      );
      await controller.load();
      await controller.setEnabled(
        AdhkarReminderKind.morning,
        true,
        city: cairo,
        configKey: configKey,
      );
      expect(
        controller.minutesToday(
          AdhkarReminderKind.morning,
          city: cairo,
          configKey: configKey,
        ),
        252 + 60,
      );

      await controller.setTime(
        AdhkarReminderKind.morning,
        6 * 60,
        city: cairo,
        configKey: configKey,
      );
      expect(
        controller.minutesToday(
          AdhkarReminderKind.morning,
          city: cairo,
          configKey: configKey,
        ),
        6 * 60,
      );
    });
  });
}
