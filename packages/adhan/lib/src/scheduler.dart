/// Decides *when* to rebuild the notification schedule, and rebuilds it.
///
/// The rule the app needs: never trust a schedule that was computed for
/// another day, another city, another calculation method or another set of
/// switches. Each sync compares a signature of exactly those inputs; when
/// it differs, every adhan notification is cancelled and re-planned from
/// the prayer times for the current city. When it matches, the app start
/// does no scheduling work at all.
library;

import 'dart:convert';

import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'gateway.dart';
import 'plan.dart';
import 'preferences.dart';
import 'store.dart';

final class AdhanSyncResult {
  const AdhanSyncResult({
    required this.reason,
    this.scheduled = 0,
    this.cancelled = 0,
    this.exact = false,
    this.permissionGranted = false,
  });

  /// `scheduled`, `fresh`, `no-prayers` or `permission-denied`.
  final String reason;
  final int scheduled;
  final int cancelled;
  final bool exact;
  final bool permissionGranted;

  bool get isBlockedByPermission => reason == 'permission-denied';
  bool get didWork => reason == 'scheduled';

  @override
  String toString() =>
      'AdhanSyncResult($reason, scheduled: $scheduled, cancelled: $cancelled, '
      'exact: $exact, permission: $permissionGranted)';
}

/// What was scheduled last time, so a fresh start can skip the work.
final class _PlanState {
  const _PlanState({this.signature = '', this.ids = const <int>[]});
  final String signature;
  final List<int> ids;
}

final class AdhanScheduler {
  AdhanScheduler({
    required this.gateway,
    required this.preferencesStore,
    required this.store,
    required this.clock,
    required this.offsetMinutesFor,
    this.planner = const AdhanPlanner(),
    this.stateKey = 'sakina.adhan.plan.v1',
  });

  final AdhanNotificationGateway gateway;
  final AdhanPreferencesStore preferencesStore;
  final KeyValueStore store;
  final DateTime Function() clock;
  final UtcOffsetResolver offsetMinutesFor;
  final AdhanPlanner planner;
  final String stateKey;

  Future<AdhanSyncResult> sync({
    required City city,
    required String configKey,
    bool requestPermission = false,
    String? fullAudioPath,
  }) async {
    final preferences = await preferencesStore.load();
    final state = await _loadState();

    if (!preferences.anyEnabled) {
      if (state.ids.isEmpty) {
        return const AdhanSyncResult(reason: 'no-prayers');
      }
      await gateway.initialize();
      await gateway.cancel(state.ids);
      await _saveState(const _PlanState());
      return AdhanSyncResult(reason: 'no-prayers', cancelled: state.ids.length);
    }

    final now = clock();
    final signature = _signatureFor(
      city: city,
      configKey: configKey,
      preferences: preferences,
      now: now,
    );
    if (state.signature == signature && state.ids.isNotEmpty) {
      return AdhanSyncResult(
        reason: 'fresh',
        scheduled: state.ids.length,
        permissionGranted: true,
      );
    }

    await gateway.initialize();
    var granted = await gateway.notificationsAllowed();
    if (!granted && requestPermission) {
      granted = await gateway.requestPermission();
    }
    if (!granted) {
      // Nothing scheduled, and no signature stored: the next sync (after
      // the user allows notifications) must try again instead of believing
      // an empty plan is current.
      await _saveState(const _PlanState());
      return const AdhanSyncResult(reason: 'permission-denied');
    }

    final exact = await gateway.canScheduleExactAlarms();
    final occurrences = planner.plan(
      city: city,
      configKey: configKey,
      now: now,
      preferences: preferences,
      offsetMinutesFor: offsetMinutesFor,
    );

    await gateway.cancel(state.ids);
    final customUri = _customUriFor(preferences, fullAudioPath: fullAudioPath);
    for (final occurrence in occurrences) {
      await gateway.schedule(
        occurrence,
        exact: exact,
        sound: preferences.effectiveSound,
        duration: preferences.duration,
        customUri: customUri,
      );
    }
    final ids = [for (final occurrence in occurrences) occurrence.id];
    await _saveState(_PlanState(signature: signature, ids: ids));

    return AdhanSyncResult(
      reason: 'scheduled',
      scheduled: occurrences.length,
      cancelled: state.ids.length,
      exact: exact,
      permissionGranted: true,
    );
  }

  /// Asks the system to allow exact alarms. Android 12+ can refuse, and
  /// then the schedule still exists but may drift by a few minutes.
  Future<bool> requestExactAlarms() async {
    await gateway.initialize();
    return gateway.requestExactAlarms();
  }

  /// Posts one adhan notification right now, with the sound the user picked,
  /// so they can prove to themselves that the alert works on their phone
  /// before it matters at Fajr.
  Future<void> testNotification({String? fullAudioPath}) async {
    await gateway.initialize();
    final preferences = await preferencesStore.load();
    await gateway.showTest(
      preferences.effectiveSound,
      duration: preferences.duration,
      customUri: _customUriFor(preferences, fullAudioPath: fullAudioPath),
    );
  }

  /// The URI of the user's own recording, when that is the sound.
  String? _customUriFor(
    AdhanPreferences preferences, {
    String? fullAudioPath,
  }) {
    final path = preferences.customRecordingId;
    if (preferences.effectiveSound == AdhanSound.custom && path != null) {
      return adhanCustomSoundUri(path);
    }
    // The full recording, once it is on the device, is a local content URI
    // like a recording: the channel plays it exactly the same way.
    if (preferences.duration == AdhanDuration.full && fullAudioPath != null) {
      return adhanCustomSoundUri(fullAudioPath);
    }
    return null;
  }

  /// What the settings screen shows next to each permission row.
  Future<bool> notificationsAllowed() async {
    await gateway.initialize();
    return gateway.notificationsAllowed();
  }

  Future<bool> canScheduleExactAlarms() async {
    await gateway.initialize();
    return gateway.canScheduleExactAlarms();
  }

  Future<void> openNotificationSettings() async {
    await gateway.initialize();
    await gateway.openNotificationSettings();
  }

  Future<void> openBatterySettings() async {
    await gateway.initialize();
    await gateway.openBatterySettings();
  }

  String _signatureFor({
    required City city,
    required String configKey,
    required AdhanPreferences preferences,
    required DateTime now,
  }) {
    final day = '${now.year}-${now.month}-${now.day}';
    return [
      city.id,
      city.timezoneId,
      configKey,
      preferences.signature,
      day,
      planner.daysAhead.toString(),
    ].join('|');
  }

  Future<_PlanState> _loadState() async {
    final raw = await store.read(stateKey);
    if (raw == null || raw.isEmpty) return const _PlanState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const _PlanState();
      final signature = decoded['signature'];
      final ids = decoded['ids'];
      return _PlanState(
        signature: signature is String ? signature : '',
        ids: [
          if (ids is List)
            for (final id in ids)
              if (id is int) id,
        ],
      );
    } on FormatException {
      return const _PlanState();
    }
  }

  Future<void> _saveState(_PlanState state) => store.write(
        stateKey,
        jsonEncode({'signature': state.signature, 'ids': state.ids}),
      );
}
