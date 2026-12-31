/// Decides *when* the adhkar reminder schedule must be rebuilt, and
/// rebuilds it.
///
/// The same rule as the adhan schedule: a plan computed for another day,
/// another city, another calculation method or another pair of settings is
/// never trusted. Each sync compares a signature of exactly those inputs.
library;

import 'dart:convert';

import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

import 'adhkar_reminder.dart';
import 'gateway.dart';
import 'plan.dart' show UtcOffsetResolver;
import 'store.dart';

final class AdhkarReminderSyncResult {
  const AdhkarReminderSyncResult({
    required this.reason,
    this.scheduled = 0,
    this.cancelled = 0,
    this.permissionGranted = true,
  });

  /// `scheduled`, `fresh`, `off` or `permission-denied`.
  final String reason;
  final int scheduled;
  final int cancelled;
  final bool permissionGranted;

  bool get isBlockedByPermission => reason == 'permission-denied';
  bool get didWork => reason == 'scheduled';

  @override
  String toString() =>
      'AdhkarReminderSyncResult($reason, scheduled: $scheduled, '
      'cancelled: $cancelled, permission: $permissionGranted)';
}

final class _PlanState {
  const _PlanState({this.signature = '', this.ids = const <int>[]});
  final String signature;
  final List<int> ids;
}

final class AdhkarReminderScheduler {
  AdhkarReminderScheduler({
    required this.gateway,
    required this.preferencesStore,
    required this.store,
    required this.clock,
    required this.offsetMinutesFor,
    this.planner = const AdhkarReminderPlanner(),
    this.stateKey = 'sakina.adhkar.reminders.plan.v1',
  });

  final AdhanNotificationGateway gateway;
  final AdhkarReminderStore preferencesStore;
  final KeyValueStore store;
  final DateTime Function() clock;
  final UtcOffsetResolver offsetMinutesFor;
  final AdhkarReminderPlanner planner;
  final String stateKey;

  Future<AdhkarReminderSyncResult> sync({
    required City city,
    required String configKey,
    bool requestPermission = false,
  }) async {
    final preferences = await preferencesStore.load();
    final state = await _loadState();

    if (!preferences.anyEnabled) {
      if (state.ids.isEmpty) {
        return const AdhkarReminderSyncResult(reason: 'off');
      }
      await gateway.initialize();
      await gateway.cancel(state.ids);
      await _saveState(const _PlanState());
      return AdhkarReminderSyncResult(
        reason: 'off',
        cancelled: state.ids.length,
      );
    }

    final now = clock();
    final signature = _signatureFor(
      city: city,
      configKey: configKey,
      preferences: preferences,
      now: now,
    );
    if (state.signature == signature && state.ids.isNotEmpty) {
      return AdhkarReminderSyncResult(
        reason: 'fresh',
        scheduled: state.ids.length,
      );
    }

    await gateway.initialize();
    var granted = await gateway.notificationsAllowed();
    if (!granted && requestPermission) {
      granted = await gateway.requestPermission();
    }
    if (!granted) {
      // No signature stored, so the next sync after the user allows
      // notifications tries again instead of trusting an empty plan.
      await _saveState(const _PlanState());
      return const AdhkarReminderSyncResult(reason: 'permission-denied');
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
    for (final occurrence in occurrences) {
      await gateway.scheduleReminder(occurrence, exact: exact);
    }
    final ids = [for (final occurrence in occurrences) occurrence.id];
    await _saveState(_PlanState(signature: signature, ids: ids));

    return AdhkarReminderSyncResult(
      reason: 'scheduled',
      scheduled: occurrences.length,
      cancelled: state.ids.length,
    );
  }

  /// The reminder time for today, in minutes from midnight, for the row's
  /// label. Null when the reminder is off or the prayer has no time today.
  int? minutesToday({
    required AdhkarReminderKind kind,
    required AdhkarReminderPreferences preferences,
    required City city,
    required String configKey,
  }) {
    final setting = preferences.forKind(kind);
    if (!setting.enabled) return null;
    final now = clock();
    final date = DateTime(now.year, now.month, now.day);
    final day = calculatePrayerTimes(
      lat: city.lat,
      lng: city.lng,
      date: date,
      utcOffsetMinutes: offsetMinutesFor(date, city.timezoneId),
      config: prayerConfigForKey(configKey),
    );
    return planner.minutesFor(kind: kind, setting: setting, day: day);
  }

  String _signatureFor({
    required City city,
    required String configKey,
    required AdhkarReminderPreferences preferences,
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
      planner.defaultOffsetMinutes.toString(),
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
