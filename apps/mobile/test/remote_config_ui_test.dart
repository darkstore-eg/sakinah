import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/announcement_notifier.dart';
import 'package:sakina_mobile/src/remote_config_controller.dart';
import 'package:sakina_mobile/src/remote_config_store.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

const _configUrl = 'https://bixel-studio.pages.dev/app/config.json';

/// An update checker that knows nothing: these tests are about the remote
/// config, and the update surface must stay out of the way.
final class _NoUpdate implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

final class _Fetch {
  _Fetch(this.body);

  String? body;
  bool throws = false;

  Future<String?> call(Uri url) async {
    if (throws) throw StateError('offline');
    return body;
  }
}

RemoteConfigController _controller({
  required RemoteConfigStore store,
  required _Fetch fetch,
}) => RemoteConfigController(
  store: store,
  fetch: fetch.call,
  url: Uri.parse(_configUrl),
  clock: () => DateTime.utc(2026, 12, 31, 12),
);

String _file({
  List<Map<String, Object?>> announcements = const [],
  Map<String, bool> flags = const {},
  int? minVersionCode,
  String? maintenance,
}) => jsonEncode({
  'announcements': announcements,
  'flags': flags,
  'min_version_code': ?minVersionCode,
  'maintenance': ?maintenance,
});

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    RemoteConfigController? controller,
    AnnouncementNotifier notifier = const SilentAnnouncementNotifier(),
  }) async {
    // Tall enough for the whole home to build, like the update surface
    // test: a short viewport would hide the banner by luck.
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _NoUpdate(),
        settingsStore: MemorySettingsStore(),
        remoteConfig: controller,
        announcementNotifier: notifier,
        versionName: '1.1.0',
        versionCode: 2,
        now: () => DateTime(2026, 12, 31, 12),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an active announcement shows a banner that opens and closes', (
    tester,
  ) async {
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(
      _file(
        announcements: [
          {
            'id': 'ramadan-1448',
            'title': 'رمضان قرّب',
            'body': 'قسم التسبيح جاهز، والأذكار اتحدّثت.',
            'date': '2026-12-20',
            'active': true,
          },
        ],
      ),
    );

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );

    expect(find.text('رمضان قرّب'), findsOneWidget);

    await tester.tap(find.text('رمضان قرّب'));
    await tester.pumpAndSettle();

    // The details screen carries the whole body and the date.
    expect(find.text('قسم التسبيح جاهز، والأذكار اتحدّثت.'), findsWidgets);
    expect(find.text('2026-12-20'), findsOneWidget);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();

    // Seen once: the banner is gone from home and stays gone.
    expect(find.text('رمضان قرّب'), findsNothing);
    expect(await store.seenAnnouncementIds(), contains('ramadan-1448'));
  });

  testWidgets('dismissing the banner records the announcement as seen', (
    tester,
  ) async {
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(
      _file(
        announcements: [
          {'id': 'a1', 'title': 'خبر أول'},
        ],
      ),
    );

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );
    expect(find.text('خبر أول'), findsOneWidget);

    await tester.tap(find.byTooltip('إخفاء'));
    await tester.pumpAndSettle();

    expect(find.text('خبر أول'), findsNothing);
    expect(await store.seenAnnouncementIds(), contains('a1'));
  });

  testWidgets('an announcement already seen on an earlier launch stays gone', (
    tester,
  ) async {
    final store = MemoryRemoteConfigStore(seen: {'a1'});
    final fetch = _Fetch(
      _file(
        announcements: [
          {'id': 'a1', 'title': 'خبر أول'},
        ],
      ),
    );

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );

    expect(find.text('خبر أول'), findsNothing);
  });

  testWidgets('notify: true raises one local notification, once', (
    tester,
  ) async {
    final notifier = MemoryAnnouncementNotifier();
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(
      _file(
        announcements: [
          {'id': 'a1', 'title': 'خبر أول', 'notify': true},
          {'id': 'a2', 'title': 'خبر تاني'},
        ],
      ),
    );

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
      notifier: notifier,
    );

    expect(notifier.shownIds, ['a1']);
    expect(await store.notifiedAnnouncementIds(), contains('a1'));
  });

  testWidgets('a maintenance message replaces the app with one screen', (
    tester,
  ) async {
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(_file(maintenance: 'بنحدّث الخدمة، جرّب بعد شوية.'));

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );

    expect(find.text('بنحدّث الخدمة، جرّب بعد شوية.'), findsOneWidget);
    expect(find.text('مواقيت اليوم'), findsNothing);
  });

  testWidgets('a build below the minimum version gets a banner that takes the '
      'person to the update row', (tester) async {
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(_file(minVersionCode: 9));

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );

    final banner = find.text('فيه نسخة جديدة من التطبيق — اضغط عشان تحدّث');
    expect(banner, findsOneWidget);

    await tester.tap(banner);
    await tester.pumpAndSettle();

    // The update row lives in settings, so the banner opens that section
    // instead of a screen of its own: home is no longer what is on show.
    expect(find.text('مواقيت اليوم'), findsNothing);
  });

  testWidgets('a failed read changes nothing and shows no error', (
    tester,
  ) async {
    final store = MemoryRemoteConfigStore();
    final fetch = _Fetch(null)..throws = true;

    await pumpApp(
      tester,
      controller: _controller(store: store, fetch: fetch),
    );

    // The app is on home, with every feature and no error banner.
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(find.textContaining('خطأ'), findsNothing);
  });

  testWidgets('the books section disappears when its flag is off', (
    tester,
  ) async {
    // The tab is offered by the shell only when the app hands it a screen,
    // and the app hands it one only when the flag is on. This is that
    // decision, rendered.
    Widget shell({required bool booksOn}) => MaterialApp(
      home: SakinaShell(
        prayers: const [
          PrayerEntry('الفجر', '05:12'),
          PrayerEntry('الظهر', '11:58'),
          PrayerEntry('العصر', '15:10'),
          PrayerEntry('المغرب', '17:02'),
          PrayerEntry('العشاء', '18:22'),
        ],
        nextPrayer: 'الظهر',
        nextPrayerTime: '11:58',
        cityName: 'القاهرة',
        hijriLabel: '١ رجب ١٤٤٨',
        qiblaBearingDegrees: 136,
        booksScreen: booksOn ? const SizedBox.shrink() : null,
      ),
    );

    await tester.pumpWidget(shell(booksOn: true));
    await tester.pumpAndSettle();
    expect(find.text(kBooksTabLabel), findsOneWidget);

    await tester.pumpWidget(shell(booksOn: false));
    await tester.pumpAndSettle();
    expect(find.text(kBooksTabLabel), findsNothing);
  });
}
