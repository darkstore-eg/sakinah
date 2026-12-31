/// The real gateway: flutter_local_notifications + the IANA timezone
/// database.
///
/// Everything scheduled here is a local notification: no push service, no
/// network, no audio download.
///
/// An adhan alert has to behave like an alarm, not like a chat message: it
/// uses an alarm-usage channel with a bundled sound, it carries
/// `CATEGORY_ALARM`, and it asks for a full-screen intent so the phone rings
/// and lights up with the screen off. Android 14+ lets the user take the
/// full-screen intent away; the notification then still arrives, just
/// without the screen waking up.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'adhkar_reminder.dart';
import 'gateway.dart';
import 'plan.dart';
import 'preferences.dart';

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

  final _taps = StreamController<String>.broadcast();

  /// The adhkar reminder channel: high importance, the phone's own
  /// notification sound, no alarm usage. A reminder to read is not an
  /// alarm, and it must not ring like the adhan does.
  static const reminderChannelId = 'sakina_adhkar_reminder_v1';

  static const _reminderChannelName = 'تذكير أذكار الصباح والمساء';
  static const _reminderChannelDescription =
      'تذكير بقراءة أذكار الصباح والمساء، في الوقت اللي تختاره';

  /// The settings screens are opened by the app's own platform channel: no
  /// plugin in this app can open "app notification settings" or "battery
  /// optimisation", and a user on a Xiaomi or an Oppo needs exactly those
  /// two screens to keep the alert alive.
  static const _settings =
      MethodChannel('com.sakina.sakina_mobile/open_settings');

  static const _channelDescription = 'تنبيه بموعد الصلاة، محسوب على الجهاز';

  /// The channel id carries the sound, because Android never changes the
  /// sound of a channel that already exists. A recording gets its own id too,
  /// so recording again is a new channel instead of a silent one.
  static String channelIdFor(
    AdhanSound sound, {
    String? recordingId,
    AdhanDuration duration = AdhanDuration.cut,
  }) {
    if (sound == AdhanSound.custom) {
      return 'sakina_adhan_custom_${recordingId ?? 'none'}_v2';
    }
    // The length is part of the id for the same reason the sound is: a
    // channel's sound never changes once it exists.
    return 'sakina_adhan_${sound.id}_${duration.id}_v2';
  }

  static AndroidNotificationSound? _soundFor(
    AdhanSound sound, {
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  }) {
    if (!sound.playsSound) return null;
    if (sound == AdhanSound.custom) {
      return customUri == null ? null : UriAndroidNotificationSound(customUri);
    }
    if (duration == AdhanDuration.full && customUri != null) {
      // The full recording, downloaded once and played from the app's own
      // directory through the FileProvider.
      return UriAndroidNotificationSound(customUri);
    }
    final resource = duration == AdhanDuration.ten
        ? sound.tenSecondResource
        : sound.soundResource;
    return resource == null
        ? null
        : RawResourceAndroidNotificationSound(resource);
  }

  static AndroidNotificationChannel channelFor(
    AdhanSound sound, {
    String? recordingId,
    String? customUri,
    AdhanDuration duration = AdhanDuration.cut,
  }) =>
      AndroidNotificationChannel(
        channelIdFor(sound, recordingId: recordingId, duration: duration),
        'تنبيه الأذان — ${sound.labelAr}',
        description: _channelDescription,
        importance: Importance.max,
        playSound: sound.playsSound,
        sound: _soundFor(sound, duration: duration, customUri: customUri),
        enableVibration: true,
        enableLights: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      );

  static AndroidNotificationDetails _androidDetails(
    AdhanSound sound, {
    required String ticker,
    String? recordingId,
    String? customUri,
    AdhanDuration duration = AdhanDuration.cut,
  }) =>
      AndroidNotificationDetails(
        channelIdFor(sound, recordingId: recordingId, duration: duration),
        'تنبيه الأذان — ${sound.labelAr}',
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        visibility: NotificationVisibility.public,
        playSound: sound.playsSound,
        sound: _soundFor(sound, duration: duration, customUri: customUri),
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        ticker: ticker,
        autoCancel: true,
      );

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    if (!_timeZonesReady) {
      tz_data.initializeTimeZones();
      _timeZonesReady = true;
    }
    await _plugin.initialize(
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) _taps.add(payload);
      },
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
      for (final sound in AdhanSound.values) {
        // The custom channel is created when a recording is chosen, since
        // its id depends on the file.
        if (sound == AdhanSound.custom) continue;
        await android.createNotificationChannel(channelFor(sound));
      }
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          reminderChannelId,
          _reminderChannelName,
          description: _reminderChannelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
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
  Future<void> openNotificationSettings() =>
      _invokeSettings('notification_settings');

  @override
  Future<void> openBatterySettings() => _invokeSettings('battery_settings');

  Future<void> _invokeSettings(String method) async {
    try {
      await _settings.invokeMethod<bool>(method);
    } on MissingPluginException {
      // iOS and tests: there is nothing to open.
    } on PlatformException {
      // The screen is not on this device; the status row still tells the
      // user what is wrong.
    }
  }

  @override
  Future<void> schedule(
    AdhanOccurrence occurrence, {
    required bool exact,
    required AdhanSound sound,
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  }) async {
    final recordingId =
        sound == AdhanSound.custom ? _recordingId(customUri) : null;
    // Android drops a notification whose channel does not exist yet, so the
    // channel for this exact sound and length is created before the alert
    // is scheduled, not only when the app starts.
    final android = _android;
    if (android != null) {
      await android.createNotificationChannel(
        channelFor(
          sound,
          recordingId: recordingId,
          customUri: customUri,
          duration: duration,
        ),
      );
    }
    await _plugin.zonedSchedule(
      id: occurrence.id,
      title: 'حان وقت صلاة ${prayerLabelAr(occurrence.prayer)}',
      body: 'الله أكبر — حان وقت الصلاة',
      scheduledDate: tz.TZDateTime.from(
        occurrence.when,
        tz.getLocation(occurrence.timezoneId),
      ),
      notificationDetails: NotificationDetails(
        android: _androidDetails(
          sound,
          ticker: 'حان وقت الصلاة',
          recordingId: recordingId,
          customUri: customUri,
          duration: duration,
        ),
        iOS: const DarwinNotificationDetails(presentSound: true),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: occurrence.key,
    );
  }

  /// The file name inside a content URI: what makes one recording's channel
  /// different from another's.
  static String? _recordingId(String? customUri) {
    if (customUri == null) return null;
    final parts = customUri.split('/');
    return parts.isEmpty ? null : parts.last;
  }

  @override
  Future<void> cancelTest() async {
    await _plugin.cancel(id: testNotificationId);
  }

  @override
  Future<void> showTest(
    AdhanSound sound, {
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  }) async {
    // The channel has to exist before the notification is posted, and the
    // previous test has to go: a second tap must not ring two adhans.
    final android = _android;
    if (android != null) {
      await android.createNotificationChannel(
        channelFor(
          sound,
          recordingId: _recordingId(customUri),
          customUri: customUri,
          duration: duration,
        ),
      );
    }
    await _plugin.cancel(id: testNotificationId);
    await _plugin.show(
      id: testNotificationId,
      title: 'تجربة التنبيه',
      body: 'كده هيبان تنبيه الأذان بالظبط. لو مش سامع حاجة، افتح '
          'صلاحيات الإشعارات من نفس الشاشة.',
      notificationDetails: NotificationDetails(
        android: _androidDetails(
          sound,
          ticker: 'تجربة التنبيه',
          recordingId: _recordingId(customUri),
          customUri: customUri,
          duration: duration,
        ),
        iOS: const DarwinNotificationDetails(presentSound: true),
      ),
      payload: 'test',
    );
  }

  @override
  Stream<String> get notificationTaps => _taps.stream;

  @override
  Future<String?> launchPayload() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      return details.notificationResponse?.payload;
    } on Object {
      // A platform without the call (tests, web): nothing launched the app.
      return null;
    }
  }

  @override
  Future<void> scheduleReminder(
    AdhkarReminderOccurrence occurrence, {
    required bool exact,
  }) async {
    await _plugin.zonedSchedule(
      id: occurrence.id,
      title: occurrence.kind.labelAr,
      body: 'وقت ${occurrence.kind.labelAr} — افتح الأذكار واقراها',
      scheduledDate: tz.TZDateTime.from(
        occurrence.when,
        tz.getLocation(occurrence.timezoneId),
      ),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          _reminderChannelName,
          channelDescription: _reminderChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
          playSound: true,
          enableVibration: true,
          autoCancel: true,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: occurrence.payload,
    );
  }

  @override
  Future<void> cancel(Iterable<int> ids) async {
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }
}
