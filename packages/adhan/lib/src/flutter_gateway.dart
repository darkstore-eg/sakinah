/// The real gateway: flutter_local_notifications + the IANA timezone
/// database.
///
/// Everything scheduled here is a local notification: no push service, no
/// network, no audio download.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'gateway.dart';
import 'plan.dart';
import 'preferences.dart';

/// ADHAN SOUND HOOK.
///
/// No adhan recording ships with this app: the licence for one is not
/// decided yet, so every notification uses the system's default sound.
/// When a recording is licensed, add it under `assets/audio/`, declare it
/// in the app's pubspec, set this constant to its asset path, and pass
/// `RawResourceAndroidNotificationSound` / `'@raw/...'` in
/// [_AndroidDetails.sound] below. Nothing else has to change: the schedule
/// itself is unaffected by which sound plays.
const String? adhanSoundAsset = null;

/// UTC offset, in minutes, in force on [date] in [timezoneId], from the
/// IANA database that ships with the timezone package. This is what the
/// planner uses for each scheduled day, so a daylight-saving change inside
/// the scheduling window is handled without a stale fixed offset.
int tzUtcOffsetMinutes(DateTime date, String timezoneId) {
  if (!_timeZonesReady) {
    tz_data.initializeTimeZones();
    _timeZonesReady = true;
  }
  final location = tz.getLocation(timezoneId);
  // Midday: a DST transition happens at 00:00 or 03:00, never at noon, so
  // the offset read here is the one in force for that day's prayers.
  final midday = tz.TZDateTime(location, date.year, date.month, date.day, 12);
  return midday.timeZoneOffset.inMinutes;
}

bool _timeZonesReady = false;

final class FlutterLocalNotificationsGateway
    implements AdhanNotificationGateway {
  FlutterLocalNotificationsGateway({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const _channelId = 'sakina_adhan_v1';
  static const _channelName = 'تنبيه الأذان';
  static const _channelDescription = 'تنبيه بموعد الصلاة، محسوب على الجهاز';

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    if (!_timeZonesReady) {
      tz_data.initializeTimeZones();
      _timeZonesReady = true;
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // Asked for at the moment the user enables a prayer, never on
          // first launch.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    final android = _android;
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
        ),
      );
    }
    _initialized = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> notificationsAllowed() async {
    final android = _android;
    if (android != null) {
      return await android.areNotificationsEnabled() ?? true;
    }
    final ios = _ios;
    if (ios != null) {
      final options = await ios.checkPermissions();
      return options?.isEnabled ?? true;
    }
    return true;
  }

  @override
  Future<bool> requestPermission() async {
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

  @override
  Future<bool> canScheduleExactAlarms() async {
    final android = _android;
    if (android == null) return true;
    return await android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> requestExactAlarms() async {
    final android = _android;
    if (android == null) return true;
    final granted = await android.requestExactAlarmsPermission() ?? false;
    if (!granted) {
      // Some builds do not return a result from that call; re-read the
      // state instead of guessing.
      return await android.canScheduleExactNotifications() ?? false;
    }
    return granted;
  }

  @override
  Future<void> schedule(AdhanOccurrence occurrence, {required bool exact}) =>
      _plugin.zonedSchedule(
        id: occurrence.id,
        title: 'حان وقت صلاة ${prayerLabelAr(occurrence.prayer)}',
        body: 'الله أكبر — حان وقت الصلاة',
        scheduledDate: tz.TZDateTime.from(
          occurrence.when,
          tz.getLocation(occurrence.timezoneId),
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            // Default system sound: no bundled adhan audio (see the hook
            // at the top of this file).
            playSound: true,
            sound: null,
          ),
          iOS: DarwinNotificationDetails(presentSound: true),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: occurrence.key,
      );

  @override
  Future<void> cancel(Iterable<int> ids) async {
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }
}
