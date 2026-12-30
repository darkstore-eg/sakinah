/// The platform seam for local notifications.
///
/// Everything above this interface is testable without Android or iOS: the
/// tests record what would have been scheduled instead of asking the
/// system.
library;

import 'plan.dart';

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

  Future<void> schedule(AdhanOccurrence occurrence, {required bool exact});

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
  Future<void> schedule(AdhanOccurrence occurrence,
      {required bool exact}) async {
    lastExact = exact;
    scheduled[occurrence.id] = occurrence;
  }

  @override
  Future<void> cancel(Iterable<int> ids) async {
    for (final id in ids) {
      scheduled.remove(id);
    }
  }
}
