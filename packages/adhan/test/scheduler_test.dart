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

const giza = City(
  id: 'giza',
  nameAr: 'الجيزة',
  nameEn: 'Giza',
  governorateAr: 'الجيزة',
  lat: 30.0131,
  lng: 31.2089,
  timezoneId: 'Africa/Cairo',
  source: 'test',
  reviewed: true,
);

void main() {
  late RecordingGateway gateway;
  late InMemoryKeyValueStore store;
  late AdhanPreferencesStore preferencesStore;
  late DateTime now;

  AdhanScheduler buildScheduler() => AdhanScheduler(
        gateway: gateway,
        preferencesStore: preferencesStore,
        store: store,
        clock: () => now,
        offsetMinutesFor: (date, timezoneId) => 180,
      );

  setUp(() {
    gateway = RecordingGateway();
    store = InMemoryKeyValueStore();
    preferencesStore = AdhanPreferencesStore(store: store);
    now = DateTime(2026, 7, 1, 0, 1);
  });

  Future<void> enable(List<Prayer> prayers) => preferencesStore.save(
        AdhanPreferences(enabled: {for (final p in prayers) p: true}),
      );

  test('does nothing while every prayer is off', () async {
    final result = await buildScheduler()
        .sync(city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(result.reason, 'no-prayers');
    expect(gateway.scheduled, isEmpty);
    expect(gateway.initialized, isFalse);
  });

  test('schedules the enabled prayers and asks for permission once', () async {
    // Notifications are not allowed yet: enabling a prayer is the moment
    // the app asks.
    gateway.allowed = false;
    await enable([Prayer.fajr, Prayer.maghrib]);
    final result = await buildScheduler().sync(
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
      requestPermission: true,
    );
    expect(result.reason, 'scheduled');
    expect(result.scheduled, 14);
    expect(gateway.scheduled, hasLength(14));
    expect(gateway.lastExact, isTrue);
    expect(gateway.permissionRequests, 1);
    expect(
      gateway.pending.map((o) => o.prayer).toSet(),
      {Prayer.fajr, Prayer.maghrib},
    );
  });

  test('a second sync on the same day does no scheduling work', () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    final scheduledAfterFirst = Map<int, AdhanOccurrence>.from(
      gateway.scheduled,
    );

    now = DateTime(2026, 7, 1, 20);
    final second = await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(second.reason, 'fresh');
    expect(gateway.scheduled.keys, scheduledAfterFirst.keys);
  });

  test('a new day rebuilds the schedule instead of trusting yesterday',
      () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');

    now = DateTime(2026, 7, 2, 0, 5);
    final second = await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(second.reason, 'scheduled');
    expect(second.cancelled, 7);
    expect(
      gateway.pending.first.when.day,
      2,
      reason: 'the plan must start from the new day',
    );
  });

  test('changing the city rebuilds the schedule', () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
    );
    expect(gateway.pending.first.cityId, 'cairo');

    // Cairo and Giza are 3 km apart, so the times can land on the same
    // minute; what must change is that the schedule is rebuilt for Giza.
    final second = await scheduler.sync(
      city: giza,
      configKey: 'egyptian_general_authority_of_survey',
    );
    expect(second.reason, 'scheduled');
    expect(second.cancelled, 7);
    expect(gateway.pending.first.cityId, 'giza');
    expect(gateway.scheduled, hasLength(7));
  });

  test('changing the calculation method rebuilds the schedule', () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    final before = gateway.pending.first.when;
    final second = await scheduler.sync(city: cairo, configKey: 'karachi');
    expect(second.reason, 'scheduled');
    expect(gateway.pending.first.when, isNot(before));
  });

  test('a denied permission schedules nothing and is retried later', () async {
    gateway.allowed = false;
    gateway.grantOnRequest = false;
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    final denied = await scheduler.sync(
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
      requestPermission: true,
    );
    expect(denied.reason, 'permission-denied');
    expect(denied.isBlockedByPermission, isTrue);
    expect(gateway.scheduled, isEmpty);

    // The user allows notifications in system settings; the next sync must
    // schedule rather than believe the empty plan is current.
    gateway.allowed = true;
    final retried = await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(retried.reason, 'scheduled');
    expect(gateway.scheduled, hasLength(7));
  });

  test('turning everything off cancels what was scheduled', () async {
    await enable([Prayer.fajr, Prayer.isha]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(gateway.scheduled, isNotEmpty);

    await preferencesStore.save(const AdhanPreferences());
    final off = await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(off.reason, 'no-prayers');
    expect(off.cancelled, 14);
    expect(gateway.scheduled, isEmpty);
  });

  test('without exact-alarm permission the schedule is still made, inexact',
      () async {
    gateway.exactAllowed = false;
    await enable([Prayer.fajr]);
    final result = await buildScheduler().sync(
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
    );
    expect(result.reason, 'scheduled');
    expect(result.exact, isFalse);
    expect(gateway.lastExact, isFalse);
    expect(gateway.scheduled, hasLength(7));
  });

  test('the schedule carries the sound the user picked', () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(gateway.lastSound, AdhanSound.chime);
  });

  test('changing the sound reschedules instead of trusting the old plan',
      () async {
    await enable([Prayer.fajr]);
    final scheduler = buildScheduler();
    await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    await preferencesStore.save(
      (await preferencesStore.load()).withSound(AdhanSound.silent),
    );
    final result = await scheduler.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(result.reason, 'scheduled');
    expect(gateway.lastSound, AdhanSound.silent);
  });

  test('the test notification uses the saved sound', () async {
    await preferencesStore
        .save(const AdhanPreferences().withSound(AdhanSound.silent));
    await buildScheduler().testNotification();
    expect(gateway.tests, 1);
    expect(gateway.lastTestSound, AdhanSound.silent);
  });

  test('the settings screens are reached through the gateway', () async {
    final scheduler = buildScheduler();
    await scheduler.openNotificationSettings();
    await scheduler.openBatterySettings();
    expect(gateway.notificationSettingsOpened, 1);
    expect(gateway.batterySettingsOpened, 1);
  });
}
