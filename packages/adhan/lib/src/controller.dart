/// Holds the adhan switches and drives the schedule.
///
/// The UI listens to this; the app composition root owns one instance. A
/// toggle saves first (so the choice survives a restart even if the OS
/// refuses notifications), then syncs.
library;

import 'package:flutter/foundation.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'preferences.dart';
import 'scheduler.dart';

final class AdhanController extends ChangeNotifier {
  AdhanController({
    required this.preferencesStore,
    required this.scheduler,
  });

  final AdhanPreferencesStore preferencesStore;
  final AdhanScheduler scheduler;

  AdhanPreferences preferences = const AdhanPreferences();
  AdhanSyncResult? lastResult;
  bool loaded = false;
  bool busy = false;

  Future<void> load() async {
    preferences = await preferencesStore.load();
    loaded = true;
    notifyListeners();
  }

  Future<AdhanSyncResult> setPrayer(
    Prayer prayer,
    bool on, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withPrayer(prayer, on);
    await preferencesStore.save(preferences);
    notifyListeners();
    // Asking for notification permission only makes sense at the moment
    // the user turns a prayer on.
    return sync(city: city, configKey: configKey, requestPermission: on);
  }

  Future<AdhanSyncResult> setAll(
    bool on, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withAll(on);
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey, requestPermission: on);
  }

  Future<AdhanSyncResult> sync({
    required City city,
    required String configKey,
    bool requestPermission = false,
  }) async {
    busy = true;
    notifyListeners();
    try {
      final result = await scheduler.sync(
        city: city,
        configKey: configKey,
        requestPermission: requestPermission,
      );
      lastResult = result;
      return result;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> requestExactAlarms() async {
    final allowed = await scheduler.requestExactAlarms();
    notifyListeners();
    return allowed;
  }

  /// Saves the chosen sound and rebuilds the schedule on its channel.
  ///
  /// The reschedule is the point: Android keeps the sound a channel was
  /// created with, so a new sound is a new channel and every pending alert
  /// has to be posted again on it.
  Future<AdhanSyncResult> setSound(
    AdhanSound sound, {
    required City city,
    required String configKey,
  }) async {
    if (preferences.sound == sound) {
      return lastResult ?? const AdhanSyncResult(reason: 'fresh');
    }
    preferences = preferences.withSound(sound);
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey);
  }

  /// Posts one notification now, with the saved sound.
  Future<void> testNotification() => scheduler.testNotification();

  Future<bool> notificationsAllowed() => scheduler.notificationsAllowed();

  Future<bool> canScheduleExactAlarms() => scheduler.canScheduleExactAlarms();

  Future<void> openNotificationSettings() =>
      scheduler.openNotificationSettings();

  Future<void> openBatterySettings() => scheduler.openBatterySettings();
}
