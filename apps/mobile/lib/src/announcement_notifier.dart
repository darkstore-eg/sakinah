import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'remote_config.dart';

/// Raises one local notification for an announcement that asked for it.
///
/// Nothing leaves the phone: this is the same on-device notification
/// machinery the adhan uses, with its own channel. No push service, no
/// token, no server — `docs/REMOTE_CONFIG.md` says so out loud.
abstract interface class AnnouncementNotifier {
  /// Shows [announcement] as a notification. Failures are the
  /// implementation's to swallow: a notification that cannot be shown must
  /// never stop the announcement itself from appearing in the app.
  Future<void> notify(Announcement announcement);
}

/// [AnnouncementNotifier] that does nothing, for a build with no
/// notification plugin and for tests that do not care.
final class SilentAnnouncementNotifier implements AnnouncementNotifier {
  const SilentAnnouncementNotifier();

  @override
  Future<void> notify(Announcement announcement) async {}
}

/// Remembers what it was asked to show. Tests use it to prove `notify:
/// true` rings once, and that `notify` absent rings not at all.
final class MemoryAnnouncementNotifier implements AnnouncementNotifier {
  final List<String> shownIds = <String>[];

  @override
  Future<void> notify(Announcement announcement) async {
    shownIds.add(announcement.id);
  }
}

/// The real notifier: one channel of its own, so an announcement is never
/// mixed up with an adhan, and a sound that respects the phone's own
/// notification settings.
final class LocalAnnouncementNotifier implements AnnouncementNotifier {
  LocalAnnouncementNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const String channelId = 'sakina_announcements_v1';
  static const String _channelName = 'إعلانات سكينة';
  static const String _channelDescription = 'خبر أو إعلان من فريق سكينة';

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Asked for at the moment a prayer alert is switched on, never by
        // an announcement: an announcement that pops a permission dialog on
        // app start is worse than one that stays in the app.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
        ),
      );
    }
    _initialized = true;
  }

  @override
  Future<void> notify(Announcement announcement) async {
    try {
      await _ensureInitialized();
      await _plugin.show(
        // One id per announcement, so a later announcement replaces nothing
        // and a repeated launch does not stack copies.
        id: _notificationIdFor(announcement.id),
        title: announcement.title,
        body: announcement.body.isEmpty ? null : announcement.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.recommendation,
            ticker: _channelName,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: announcement.id,
      );
    } on Object {
      // A refused permission, a platform without the plugin, a broken
      // channel: the announcement is still in the app, which is the part
      // that matters.
      return;
    }
  }

  /// A stable 31-bit id from the announcement's own id, so the same
  /// announcement always lands on the same notification.
  static int _notificationIdFor(String id) {
    var hash = 0;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }
}

/// True on platforms where a local notification can be shown at all. The
/// web build has no notification plugin and gets none.
bool get announcementsCanNotify =>
    Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
