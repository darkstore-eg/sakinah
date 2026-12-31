/// The one local notification the fasting section schedules.
///
/// A reminder to fast tomorrow is a reminder, not an alarm: it uses its own
/// channel at the phone's own notification sound, it is scheduled inexactly
/// so no exact-alarm permission is needed, and it is rebuilt on every
/// launch and on every change of the settings. Nothing here reaches a
/// server: the whole schedule is computed on the device from the same Hijri
/// calendar the rest of the app shows.
library;

import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sakina_fasting/sakina_fasting.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final class FastingNotifier {
  FastingNotifier({
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? clock,
    KeyValueStore? store,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _clock = clock ?? DateTime.now,
       _store = store ?? SharedPreferencesKeyValueStore();

  /// The channel. High enough to show in the shade and to make a sound, and
  /// its own id so a change here can never alter the adhan's channel.
  static const String channelId = 'sakina_fasting_reminder_v1';
  static const String _channelName = 'تذكير الصيام';
  static const String _channelDescription =
      'إشعار ليلة الصيام: بكرة الاثنين، أو الأيام البيض، أو رمضان';

  static const String _stateKey = 'sakina.fasting.reminders.plan.v1';

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _clock;
  final KeyValueStore _store;

  bool _initialized = false;

  static bool _timeZonesReady = false;

  /// Rebuilds the schedule when it is stale.
  ///
  /// [requestPermission] is true only when the person just switched the
  /// reminder on: asking for notification permission at first launch is the
  /// one thing that makes people refuse it.
  Future<void> sync({
    required FastingPreferences preferences,
    required String timezoneId,
    int hijriAdjustmentDays = 0,
    bool requestPermission = false,
  }) async {
    final state = await _loadState();

    if (!preferences.reminderEnabled) {
      if (state.ids.isEmpty) return;
      await _initialize();
      await _cancel(state.ids);
      await _saveState(const _PlanState());
      return;
    }

    final now = _clock();
    final signature = [
      preferences.reminderMinutes,
      hijriAdjustmentDays,
      timezoneId,
      '${now.year}-${now.month}-${now.day}',
    ].join('|');
    if (state.signature == signature && state.ids.isNotEmpty) return;

    await _initialize();
    var granted = await _notificationsAllowed();
    if (!granted && requestPermission) granted = await _requestPermission();
    if (!granted) {
      // No signature is kept, so the next sync after the person allows
      // notifications tries again instead of trusting an empty plan.
      await _saveState(const _PlanState());
      return;
    }

    final occurrences = const FastingReminderPlanner().plan(
      now: now,
      preferences: preferences,
      hijriAdjustmentDays: hijriAdjustmentDays,
    );

    await _cancel(state.ids);
    final location = tz.getLocation(timezoneId);
    for (final occurrence in occurrences) {
      await _plugin.zonedSchedule(
        id: occurrence.id,
        title: occurrence.titleAr,
        body: occurrence.bodyAr,
        scheduledDate: tz.TZDateTime.from(occurrence.when, location),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.public,
            playSound: true,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(presentSound: true),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'fasting',
      );
    }
    await _saveState(
      _PlanState(
        signature: signature,
        ids: <int>[for (final occurrence in occurrences) occurrence.id],
      ),
    );
  }

  /// Drops every reminder the schedule wrote. Called when the person turns
  /// the switch off, so nothing rings after they said stop.
  Future<void> cancelAll() async {
    final state = await _loadState();
    if (state.ids.isEmpty) return;
    await _initialize();
    await _cancel(state.ids);
    await _saveState(const _PlanState());
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    if (!_timeZonesReady) {
      tz_data.initializeTimeZones();
      _timeZonesReady = true;
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  Future<void> _cancel(Iterable<int> ids) async {
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<bool> _notificationsAllowed() async {
    final android = _android;
    if (android != null) return await android.areNotificationsEnabled() ?? true;
    final ios = _ios;
    if (ios != null) {
      final options = await ios.checkPermissions();
      return options?.isEnabled ?? true;
    }
    return true;
  }

  Future<bool> _requestPermission() async {
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _ios;
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    return true;
  }

  Future<_PlanState> _loadState() async {
    final raw = await _store.read(_stateKey);
    if (raw == null || raw.isEmpty) return const _PlanState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const _PlanState();
      final signature = decoded['signature'];
      final ids = decoded['ids'];
      return _PlanState(
        signature: signature is String ? signature : '',
        ids: <int>[
          if (ids is List)
            for (final id in ids)
              if (id is int) id,
        ],
      );
    } on FormatException {
      return const _PlanState();
    }
  }

  Future<void> _saveState(_PlanState state) => _store.write(
    _stateKey,
    jsonEncode(<String, Object?>{
      'signature': state.signature,
      'ids': state.ids,
    }),
  );
}

final class _PlanState {
  const _PlanState({this.signature = '', this.ids = const <int>[]});

  final String signature;
  final List<int> ids;
}
