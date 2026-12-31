/// Holds the two adhkar reminder settings and drives their schedule.
///
/// The UI listens to this; the app composition root owns one instance. A
/// switch or a time is saved first, so the choice survives a restart even if
/// the OS then refuses notifications, and the schedule is rebuilt after.
library;

import 'package:flutter/foundation.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'adhkar_reminder.dart';
import 'reminder_scheduler.dart';

final class AdhkarReminderController extends ChangeNotifier {
  AdhkarReminderController({
    required this.preferencesStore,
    required this.scheduler,
  });

  final AdhkarReminderStore preferencesStore;
  final AdhkarReminderScheduler scheduler;

  AdhkarReminderPreferences preferences = const AdhkarReminderPreferences();
  AdhkarReminderSyncResult? lastResult;
  bool loaded = false;

  Future<void> load() async {
    preferences = await preferencesStore.load();
    loaded = true;
    notifyListeners();
  }

  /// Switches one reminder on or off. Turning one on is the moment the app
  /// asks for notification permission, never first launch.
  Future<void> setEnabled(
    AdhkarReminderKind kind,
    bool on, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withSetting(
      kind,
      preferences.forKind(kind).withEnabled(on),
    );
    await preferencesStore.save(preferences);
    notifyListeners();
    await sync(city: city, configKey: configKey, requestPermission: on);
  }

  /// Sets the time. Null goes back to following the prayer.
  Future<void> setTime(
    AdhkarReminderKind kind,
    int? minutes, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withSetting(
      kind,
      preferences.forKind(kind).withTime(minutes),
    );
    await preferencesStore.save(preferences);
    notifyListeners();
    await sync(city: city, configKey: configKey);
  }

  Future<void> sync({
    required City city,
    required String configKey,
    bool requestPermission = false,
  }) async {
    lastResult = await scheduler.sync(
      city: city,
      configKey: configKey,
      requestPermission: requestPermission,
    );
    notifyListeners();
  }

  /// The reminder time today, in minutes from midnight, for the row's
  /// label. Null when the reminder is off.
  int? minutesToday(
    AdhkarReminderKind kind, {
    required City city,
    required String configKey,
  }) =>
      scheduler.minutesToday(
        kind: kind,
        preferences: preferences,
        city: city,
        configKey: configKey,
      );
}
