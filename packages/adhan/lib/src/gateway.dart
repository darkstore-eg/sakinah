/// The platform seam for local notifications.
///
/// Everything above this interface is testable without Android or iOS: the
/// tests record what would have been scheduled instead of asking the
/// system.
library;

import 'dart:async';

import 'adhkar_reminder.dart';
import 'plan.dart';
import 'preferences.dart';

/// The id of the "try it now" notification. Far away from the ids the
/// planner hands out, so a test can never collide with a real prayer.
const int testNotificationId = 990001;

/// Where a recorded adhan lives as a URI the notification system can read.
/// The file is written into the app's own directory and shared through the
/// app's FileProvider, because a `file://` URI is refused on Android 7+.
String adhanCustomSoundUri(String recordingPath) =>
    'content://com.sakina.sakina_mobile.fileprovider/adhan/'
    '${recordingPath.split('/').last}';

abstract interface class AdhanNotificationGateway {
  /// One-time plugin setup (channels, timezone database).
  Future<void> initialize();

  /// Whether the OS currently allows this app to post notifications
  /// (Android 13+ POST_NOTIFICATIONS, iOS alert permission).
  Future<bool> notificationsAllowed();

  /// Asks the OS. Returns whether notifications are allowed afterwards.
  Future<bool> requestPermission();

  /// Android 12+ exact alarms; always true where the concept does not
  /// exist (iOS, older Android).
  Future<bool> canScheduleExactAlarms();

  /// Opens the system screen where exact alarms can be allowed. Returns
  /// whether they are allowed afterwards.
  Future<bool> requestExactAlarms();

  Future<void> schedule(
    AdhanOccurrence occurrence, {
    required bool exact,
    required AdhanSound sound,
    AdhanDuration duration,
    String? customUri,
  });

  /// Posts one notification immediately, so the user can hear and see
  /// exactly what an adhan alert looks like on their own phone.
  Future<void> showTest(
    AdhanSound sound, {
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  });

  /// Removes the test notification, which stops whatever sound it is
  /// still ringing with. A tap on another sound must not leave the
  /// previous one playing.
  Future<void> cancelTest();

  /// Opens the OS screens a user has to visit by hand when the app is not
  /// allowed to notify or is being killed in the background.
  /// Schedules one adhkar reminder on the reminder channel. The payload
  /// carries `adhkar:<kind>`, so a tap opens the adhkar section.
  Future<void> scheduleReminder(
    AdhkarReminderOccurrence occurrence, {
    required bool exact,
  });

  /// The payloads of notifications the user tapped while the app is
  /// running. An adhan alert and the test notification are on this stream
  /// too; the caller filters for what it knows.
  Stream<String> get notificationTaps;

  /// The payload of the notification that launched the app, when the app
  /// was opened by tapping one. Null when it was opened any other way.
  Future<String?> launchPayload();

  Future<void> openNotificationSettings();

  Future<void> openBatterySettings();

  Future<void> cancel(Iterable<int> ids);
}

/// Records what would be scheduled. Used by the tests and by any platform
/// where adhan notifications are not wired yet, so the rest of the app
/// behaves the same.
final class RecordingGateway implements AdhanNotificationGateway {
  RecordingGateway({
    this.allowed = true,
    this.exactAllowed = true,
    this.grantOnRequest = true,
  });

  bool allowed;
  bool exactAllowed;
  bool grantOnRequest;
  bool initialized = false;
  int permissionRequests = 0;
  int exactAlarmRequests = 0;

  /// Currently scheduled, by notification id.
  final Map<int, AdhanOccurrence> scheduled = <int, AdhanOccurrence>{};

  /// Last `exact` flag used for a schedule call.
  bool? lastExact;

  /// Last sound a schedule call used, and the sound of the last test.
  AdhanSound? lastSound;
  AdhanSound? lastTestSound;
  String? lastCustomUri;
  AdhanDuration? lastDuration;
  int tests = 0;
  int notificationSettingsOpened = 0;
  int testCancels = 0;
  int batterySettingsOpened = 0;

  /// The reminders scheduled, in the order they were asked for.
  final List<AdhkarReminderOccurrence> reminders = <AdhkarReminderOccurrence>[];

  /// Last `exact` flag used for a reminder.
  bool? lastReminderExact;

  /// What the app is told it was launched with, and what a test taps.
  String? launchPayloadValue;

  final _taps = StreamController<String>.broadcast();

  @override
  Stream<String> get notificationTaps => _taps.stream;

  /// Simulates a tap on a notification carrying [payload].
  void tap(String payload) => _taps.add(payload);

  List<AdhanOccurrence> get pending =>
      scheduled.values.toList()..sort((a, b) => a.when.compareTo(b.when));

  @override
  Future<void> initialize() async => initialized = true;

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    if (grantOnRequest) allowed = true;
    return allowed;
  }

  @override
  Future<bool> canScheduleExactAlarms() async => exactAllowed;

  @override
  Future<bool> requestExactAlarms() async {
    exactAlarmRequests++;
    return exactAllowed;
  }

  @override
  Future<void> schedule(
    AdhanOccurrence occurrence, {
    required bool exact,
    required AdhanSound sound,
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  }) async {
    lastExact = exact;
    lastSound = sound;
    lastDuration = duration;
    lastCustomUri = customUri;
    scheduled[occurrence.id] = occurrence;
  }

  @override
  Future<void> showTest(
    AdhanSound sound, {
    AdhanDuration duration = AdhanDuration.cut,
    String? customUri,
  }) async {
    tests++;
    lastTestSound = sound;
    lastDuration = duration;
    lastCustomUri = customUri;
  }

  @override
  Future<void> cancelTest() async {
    testCancels++;
  }

  @override
  Future<void> scheduleReminder(
    AdhkarReminderOccurrence occurrence, {
    required bool exact,
  }) async {
    lastReminderExact = exact;
    reminders.add(occurrence);
  }

  @override
  Future<String?> launchPayload() async => launchPayloadValue;

  @override
  Future<void> openNotificationSettings() async {
    notificationSettingsOpened++;
  }

  @override
  Future<void> openBatterySettings() async {
    batterySettingsOpened++;
  }

  @override
  Future<void> cancel(Iterable<int> ids) async {
    final cancelled = ids.toSet();
    for (final id in cancelled) {
      scheduled.remove(id);
    }
    reminders.removeWhere((reminder) => cancelled.contains(reminder.id));
  }
}
