import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Says, once per version, that a newer build is on the phone and waiting for
/// the one tap that installs it.
///
/// This notification is also what draws the dot on the app's own icon on the
/// launcher: Android shows that dot from a notification, not from the app.
/// Nothing leaves the phone — no push service, no token, no server.
abstract interface class UpdateNotifier {
  /// Shows the notice for [versionCode]. An implementation shows it once per
  /// version, however often it is asked.
  Future<void> downloaded({required String version, required int versionCode});
}

/// Does nothing: a build with no notification plugin, and tests that do not
/// care.
final class SilentUpdateNotifier implements UpdateNotifier {
  const SilentUpdateNotifier();

  @override
  Future<void> downloaded({
    required String version,
    required int versionCode,
  }) async {}
}

/// Remembers what it was asked to show, so a test can prove one notice per
/// version and no notice for the same version twice.
final class MemoryUpdateNotifier implements UpdateNotifier {
  final List<int> shown = <int>[];

  @override
  Future<void> downloaded({
    required String version,
    required int versionCode,
  }) async {
    if (shown.contains(versionCode)) return;
    shown.add(versionCode);
  }
}

/// Where the last announced version code is kept, so a restart does not ring
/// the same notice again.
abstract interface class NotifiedVersionStore {
  Future<int?> lastNotified();
  Future<void> markNotified(int versionCode);
}

/// [NotifiedVersionStore] on the phone's own preferences.
final class PreferencesNotifiedVersionStore implements NotifiedVersionStore {
  const PreferencesNotifiedVersionStore();

  static const String _key = 'update_notified_version_code';

  @override
  Future<int?> lastNotified() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key);
  }

  @override
  Future<void> markNotified(int versionCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, versionCode);
  }
}

/// The real notifier: one quiet channel of its own, so an update never looks
/// like an adhan or an announcement, and never rings like one.
final class LocalUpdateNotifier implements UpdateNotifier {
  LocalUpdateNotifier({
    FlutterLocalNotificationsPlugin? plugin,
    this.store = const PreferencesNotifiedVersionStore(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final NotifiedVersionStore store;
  bool _initialized = false;

  static const String channelId = 'sakina_update_v1';
  static const String _channelName = 'تحديثات سكينة';

  /// One id for every update notice: a newer build replaces the older notice
  /// instead of stacking a second copy in the shade.
  static const int notificationId = 0x5A4B1;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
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
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          _channelName,
          description: 'نسخة جديدة اتنزلت وجاهزة تثبت',
          // Low: it belongs in the shade and may draw the icon dot, but it
          // must not ring or jump in front of what the person is doing.
          importance: Importance.low,
          playSound: false,
          showBadge: true,
        ),
      );
    }
    _initialized = true;
  }

  @override
  Future<void> downloaded({
    required String version,
    required int versionCode,
  }) async {
    try {
      if (await store.lastNotified() == versionCode) return;
      await _ensureInitialized();
      await _plugin.show(
        id: notificationId,
        title: 'فيه نسخة جديدة من سكينة',
        body: version.isEmpty
            ? 'النسخة الجديدة اتنزلت وجاهزة — افتح التطبيق واضغط «ثبّت».'
            : 'النسخة $version اتنزلت وجاهزة — افتح التطبيق واضغط «ثبّت».',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            _channelName,
            channelDescription: 'نسخة جديدة اتنزلت وجاهزة تثبت',
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            onlyAlertOnce: true,
            autoCancel: true,
            category: AndroidNotificationCategory.status,
          ),
          iOS: DarwinNotificationDetails(presentSound: false),
        ),
      );
      await store.markNotified(versionCode);
    } on Object {
      // A refused permission or a platform without the plugin: the dot in the
      // bar and the row in settings still say the update is there.
      return;
    }
  }
}

/// True where a local notification can be shown at all. The web build has no
/// notification plugin and gets none.
bool get updateCanNotify =>
    Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
