import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_mobile/src/remote_config.dart';
import 'package:sakina_mobile/src/remote_config_controller.dart';
import 'package:sakina_mobile/src/remote_config_store.dart';

const _configUrl = 'https://bixel-studio.pages.dev/app/config.json';

final _fullFile = jsonEncode({
  'announcements': [
    {
      'id': 'ramadan-1448',
      'title': 'رمضان قرّب',
      'body': 'قسم التسبيح جاهز، والأذكار اتحدّثت.',
      'date': '2026-12-20',
      'active': true,
      'link': 'https://bixel-studio.pages.dev/ramadan',
      'notify': true,
    },
    {
      'id': 'old-news',
      'title': 'خبر قديم',
      'date': '2026-11-01',
      'active': false,
    },
    {'id': 'newer-news', 'title': 'خبر أحدث', 'date': '2026-12-28'},
  ],
  'flags': {
    'books_search': false,
    'tasbih': true,
    'adhkar_reminders': false,
    'not_a_bool': 'false',
  },
  'min_version_code': 5,
  'maintenance': 'بنحدّث الخدمة، جرّب تاني بعد شوية.',
});

/// A fetcher that counts calls and answers with whatever the test set.
final class _FakeFetcher {
  _FakeFetcher(this.body);

  String? body;
  bool throws = false;
  int calls = 0;

  Future<String?> call(Uri url) async {
    calls++;
    if (throws) throw StateError('offline');
    return body;
  }
}

RemoteConfigController _controller({
  required RemoteConfigStore store,
  required _FakeFetcher fetch,
  DateTime? now,
}) => RemoteConfigController(
  store: store,
  fetch: fetch.call,
  url: Uri.parse(_configUrl),
  clock: () => now ?? DateTime.utc(2026, 12, 31, 12),
);

void main() {
  group('RemoteConfig.tryParse', () {
    test('reads announcements, flags, the minimum version and maintenance', () {
      final config = RemoteConfig.tryParse(_fullFile);

      expect(config, isNotNull);
      expect(config!.announcements, hasLength(3));
      expect(config.minVersionCode, 5);
      expect(config.maintenanceMessage, 'بنحدّث الخدمة، جرّب تاني بعد شوية.');
      expect(config.isEnabled(RemoteFlags.booksSearch), isFalse);
      expect(config.isEnabled(RemoteFlags.adhkarReminders), isFalse);
      expect(config.isEnabled(RemoteFlags.tasbih), isTrue);
      // A flag the file never mentions is on: a missing key can never hide
      // a section by accident.
      expect(config.isEnabled('something_new'), isTrue);
      // A flag whose value is not a boolean is ignored, not coerced.
      expect(config.isEnabled('not_a_bool'), isTrue);

      final first = config.announcements.first;
      expect(first.id, 'ramadan-1448');
      expect(first.notify, isTrue);
      expect(first.link, Uri.parse('https://bixel-studio.pages.dev/ramadan'));
      expect(first.date, DateTime.utc(2026, 12, 20));
      expect(config.announcements[1].active, isFalse);
    });

    test('drops entries it cannot show or remember, keeps the rest', () {
      final config = RemoteConfig.tryParse(
        jsonEncode({
          'announcements': [
            {'id': '', 'title': 'بدون معرّف'},
            {'id': 'no-title'},
            {
              'id': 'bad-link',
              'title': 'لينك مش آمن',
              'link': 'http://x.test/a',
            },
            {'id': 'bad-active', 'title': 'active نص', 'active': 'false'},
            {'id': 'dup', 'title': 'أول مرة'},
            {'id': 'dup', 'title': 'تاني مرة'},
            {'id': 'ok', 'title': 'سليم'},
          ],
        }),
      );

      expect(config, isNotNull);
      final ids = [for (final a in config!.announcements) a.id];
      // The duplicate keeps its first copy only: "seen" must mean one
      // thing for one id.
      expect(ids, ['bad-link', 'dup', 'ok']);
      expect(config.announcements[1].title, 'أول مرة');
      expect(config.announcements.first.link, isNull);
    });

    test('a document that is not a JSON object is no config at all', () {
      expect(RemoteConfig.tryParse('not json'), isNull);
      expect(RemoteConfig.tryParse(''), isNull);
      expect(RemoteConfig.tryParse('[]'), isNull);
      expect(RemoteConfig.tryParse(null), isNull);
    });

    test('an unreadable minimum is not a gate', () {
      final config = RemoteConfig.tryParse(
        jsonEncode({'min_version_code': 'later'}),
      );
      expect(config!.minVersionCode, isNull);
      expect(config.requiresUpdate(1), isFalse);
    });

    test('maintenance accepts the object spelling too', () {
      final config = RemoteConfig.tryParse(
        jsonEncode({
          'maintenance': {'message': 'شغل صيانة'},
        }),
      );
      expect(config!.maintenanceMessage, 'شغل صيانة');
    });

    test('requiresUpdate compares against the running version code', () {
      final config = RemoteConfig.tryParse(jsonEncode({'min_version_code': 7}));
      expect(config!.requiresUpdate(6), isTrue);
      expect(config.requiresUpdate(7), isFalse);
      expect(config.requiresUpdate(8), isFalse);
      expect(RemoteConfig.empty.requiresUpdate(0), isFalse);
    });
  });

  group('unseen announcements', () {
    test('only active, unseen ones, newest first', () {
      final config = RemoteConfig.tryParse(_fullFile)!;
      final unseen = config.unseenAnnouncements({'ramadan-1448'});

      expect([for (final a in unseen) a.id], ['newer-news']);
      expect(
        config.unseenAnnouncements({'ramadan-1448', 'newer-news'}),
        isEmpty,
      );
    });
  });

  group('RemoteConfigController', () {
    test('a good read is applied and cached', () async {
      final store = MemoryRemoteConfigStore();
      final fetch = _FakeFetcher(_fullFile);
      final controller = _controller(store: store, fetch: fetch);

      await controller.load();

      expect(controller.loaded, isTrue);
      expect(controller.source, RemoteConfigSource.network);
      expect(controller.config.isEnabled(RemoteFlags.booksSearch), isFalse);
      expect(store.writes, 1);
      expect(await store.readBody(), _fullFile);
      expect(await store.readFetchedAt(), DateTime.utc(2026, 12, 31, 12));
    });

    test('a failed read keeps the cached config and throws nothing', () async {
      final store = MemoryRemoteConfigStore(
        body: _fullFile,
        fetchedAt: DateTime.utc(2026, 12, 30, 12),
      );
      final fetch = _FakeFetcher(null)..throws = true;
      final controller = _controller(store: store, fetch: fetch);

      await controller.load();

      expect(controller.source, RemoteConfigSource.cache);
      expect(controller.config.isEnabled(RemoteFlags.booksSearch), isFalse);
      expect(fetch.calls, 1);
      expect(store.writes, 0);
    });

    test('no cache and no answer leaves every feature on', () async {
      final store = MemoryRemoteConfigStore();
      final fetch = _FakeFetcher(null)..throws = true;
      final controller = _controller(store: store, fetch: fetch);

      await controller.load();

      expect(controller.loaded, isFalse);
      expect(controller.source, RemoteConfigSource.none);
      expect(controller.config.isEnabled(RemoteFlags.booksSearch), isTrue);
      expect(controller.config.announcements, isEmpty);
      expect(controller.config.maintenanceMessage, isNull);
    });

    test('a fresh cache makes no request at all', () async {
      final now = DateTime.utc(2026, 12, 31, 12);
      final store = MemoryRemoteConfigStore(
        body: _fullFile,
        fetchedAt: now.subtract(const Duration(hours: 1)),
      );
      final fetch = _FakeFetcher(_fullFile);
      final controller = _controller(store: store, fetch: fetch, now: now);

      await controller.load();

      expect(fetch.calls, 0);
      expect(controller.source, RemoteConfigSource.cache);
      expect(store.writes, 0);
    });

    test('a cache older than six hours is refreshed once', () async {
      final now = DateTime.utc(2026, 12, 31, 12);
      final store = MemoryRemoteConfigStore(
        body: jsonEncode({
          'flags': {'books_search': true},
        }),
        fetchedAt: now.subtract(const Duration(hours: 7)),
      );
      final fetch = _FakeFetcher(_fullFile);
      final controller = _controller(store: store, fetch: fetch, now: now);

      await controller.load();

      expect(fetch.calls, 1);
      expect(controller.source, RemoteConfigSource.network);
      expect(controller.config.isEnabled(RemoteFlags.booksSearch), isFalse);
    });

    test('a body that does not parse never replaces a good cache', () async {
      final store = MemoryRemoteConfigStore(
        body: _fullFile,
        fetchedAt: DateTime.utc(2026, 12, 1),
      );
      final fetch = _FakeFetcher('<html>502 Bad Gateway</html>');
      final controller = _controller(store: store, fetch: fetch);

      await controller.load();

      expect(store.writes, 0);
      expect(await store.readBody(), _fullFile);
      expect(controller.source, RemoteConfigSource.cache);
      expect(controller.config.isEnabled(RemoteFlags.booksSearch), isFalse);
    });

    test('a timestamp from the future is treated as stale', () async {
      final now = DateTime.utc(2026, 12, 31, 12);
      final store = MemoryRemoteConfigStore(
        body: _fullFile,
        fetchedAt: now.add(const Duration(days: 2)),
      );
      final fetch = _FakeFetcher(_fullFile);
      final controller = _controller(store: store, fetch: fetch, now: now);

      await controller.load();

      expect(fetch.calls, 1);
    });

    test('onChanged fires when the config in hand changes', () async {
      final store = MemoryRemoteConfigStore();
      final fetch = _FakeFetcher(_fullFile);
      final controller = _controller(store: store, fetch: fetch);
      var changes = 0;
      controller.onChanged = () => changes++;

      await controller.load();

      expect(changes, 1);
    });
  });
}
