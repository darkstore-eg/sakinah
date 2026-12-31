import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';

import 'fakes.dart';

/// One pack the manager can install: a real SQLite database, gzipped.
({List<int> gz, int dbBytes, String sha}) buildPack(Directory work) {
  final path = '${work.path}/pack.db';
  tafsirDatabase(
    path,
    editions: <(String, String, Map<(int, int), String>)>[
      ('saadi', 'تفسير السعدي', <(int, int), String>{(1, 1): 'تفسير'}),
    ],
  );
  final dbBytes = File(path).readAsBytesSync();
  final gz = gzipped(dbBytes);
  return (gz: gz, dbBytes: dbBytes.length, sha: sha256OfBytes(gz));
}

String catalogWith({
  required List<int> gz,
  required String sha,
  required int unpackedBytes,
  String version = '1.0.0',
}) => jsonEncode(<String, Object?>{
  'schema': 1,
  'packs': <Object?>[
    <String, Object?>{
      'id': 'tafsir-saadi',
      'name': 'تفسير السعدي',
      'description': 'تيسير الكريم الرحمن',
      'kind': 'tafsir',
      'format': 'sqlite-gz',
      'version': version,
      'size': gz.length,
      'unpacked_size': unpackedBytes,
      'sha256': sha,
      'url': 'https://bixel-studio.pages.dev/packs/tafsir-saadi.db.gz',
      'edition': <String, Object?>{'id': 'saadi', 'name_ar': 'تفسير السعدي'},
    },
  ],
});

void main() {
  setUpAll(useSystemSqlite);

  late Directory root;
  late Directory work;

  setUp(() {
    root = tempDirectory('manager');
    work = tempDirectory('manager-work');
  });
  tearDown(() {
    for (final directory in <Directory>[root, work]) {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    }
  });

  test(
    'lists what the catalog offers, before anything is downloaded',
    () async {
      final pack = buildPack(work);
      final server = FakePackServer(pack.gz);
      final manager = PackManager(
        store: PackStore(root: root),
        downloader: PackDownloader(get: server.http, directory: root),
        catalogUrl: Uri.parse(
          'https://bixel-studio.pages.dev/packs/index.json',
        ),
        catalogFetch: FakeCatalog(
          catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
        ).fetch,
      );
      await manager.refresh();
      expect(manager.packs, hasLength(1));
      expect(manager.packs.single.status, PackStatus.notInstalled);
      expect(manager.packs.single.totalBytes, pack.gz.length);
      expect(manager.catalogError, isNull);
      manager.dispose();
    },
  );

  test(
    'installs a pack and reports it installed, with the file on disk',
    () async {
      final pack = buildPack(work);
      final server = FakePackServer(pack.gz, chunkSize: 1024);
      final store = PackStore(root: root);
      final manager = PackManager(
        store: store,
        downloader: PackDownloader(get: server.http, directory: root),
        catalogUrl: Uri.parse(
          'https://bixel-studio.pages.dev/packs/index.json',
        ),
        catalogFetch: FakeCatalog(
          catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
        ).fetch,
      );
      await manager.refresh();
      final progress = <double>[];
      manager.addListener(() {
        final state = manager.stateOf('tafsir-saadi');
        if (state?.status == PackStatus.downloading) {
          progress.add(state!.progress);
        }
      });

      await manager.install('tafsir-saadi');

      final state = manager.stateOf('tafsir-saadi')!;
      expect(state.status, PackStatus.installed);
      expect(state.isUsable, isTrue);
      expect(progress, isNotEmpty);
      expect(progress.last, closeTo(1, 0.001));
      final files = manager.installedFiles(PackKind.tafsir);
      expect(files, hasLength(1));
      expect(File(files.single.path).existsSync(), isTrue);
      expect(files.single.editionId, 'saadi');
      manager.dispose();
    },
  );

  test('a newer catalog version shows as an update, not a reinstall', () async {
    final pack = buildPack(work);
    final store = PackStore(root: root);
    final downloader = PackDownloader(
      get: FakePackServer(pack.gz).http,
      directory: root,
    );
    final old = PackManager(
      store: store,
      downloader: downloader,
      catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
      catalogFetch: FakeCatalog(
        catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
      ).fetch,
    );
    await old.refresh();
    await old.install('tafsir-saadi');
    old.dispose();

    final newer = PackManager(
      store: PackStore(root: root),
      downloader: downloader,
      catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
      catalogFetch: FakeCatalog(
        catalogWith(
          gz: pack.gz,
          sha: pack.sha,
          unpackedBytes: pack.dbBytes,
          version: '1.1.0',
        ),
      ).fetch,
    );
    await newer.refresh();
    expect(newer.stateOf('tafsir-saadi')!.status, PackStatus.updateAvailable);
    newer.dispose();
  });

  test(
    'an offline start still lists the packs from the cached catalog',
    () async {
      final pack = buildPack(work);
      final cache = '${root.path}/catalog.json';
      final online = PackManager(
        store: PackStore(root: root),
        downloader: PackDownloader(
          get: FakePackServer(pack.gz).http,
          directory: root,
        ),
        catalogUrl: Uri.parse(
          'https://bixel-studio.pages.dev/packs/index.json',
        ),
        catalogFetch: FakeCatalog(
          catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
        ).fetch,
        catalogCachePath: cache,
      );
      await online.refresh();
      online.dispose();
      expect(File(cache).existsSync(), isTrue);

      final offline = PackManager(
        store: PackStore(root: root),
        downloader: PackDownloader(
          get: FakePackServer(pack.gz).http,
          directory: root,
        ),
        catalogUrl: Uri.parse(
          'https://bixel-studio.pages.dev/packs/index.json',
        ),
        catalogFetch: FakeCatalog(
          '',
          error: const SocketException('offline'),
        ).fetch,
        catalogCachePath: cache,
      );
      await offline.refresh();
      expect(offline.packs, hasLength(1));
      expect(offline.packs.single.nameAr, 'تفسير السعدي');
      expect(offline.catalogError, contains('آخر قايمة محفوظة'));
      offline.dispose();
    },
  );

  test('with no catalog and no cache the library says so', () async {
    final manager = PackManager(
      store: PackStore(root: root),
      downloader: PackDownloader(
        get: FakePackServer(const <int>[]).http,
        directory: root,
      ),
      catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
      catalogFetch: FakeCatalog(
        '',
        error: const SocketException('offline'),
      ).fetch,
    );
    await manager.refresh();
    expect(manager.packs, isEmpty);
    expect(manager.catalogError, isNotNull);
    manager.dispose();
  });

  test('removing an installed pack empties the list it feeds', () async {
    final pack = buildPack(work);
    final manager = PackManager(
      store: PackStore(root: root),
      downloader: PackDownloader(
        get: FakePackServer(pack.gz).http,
        directory: root,
      ),
      catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
      catalogFetch: FakeCatalog(
        catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
      ).fetch,
    );
    await manager.refresh();
    await manager.install('tafsir-saadi');
    expect(manager.installedFiles(PackKind.tafsir), hasLength(1));

    await manager.remove('tafsir-saadi');
    expect(manager.stateOf('tafsir-saadi')!.status, PackStatus.notInstalled);
    expect(manager.installedFiles(PackKind.tafsir), isEmpty);
    expect(Directory('${root.path}/tafsir-saadi').existsSync(), isFalse);
    manager.dispose();
  });

  test('a download that fails leaves a retry, not a stuck row', () async {
    final pack = buildPack(work);
    final server = FakePackServer(pack.gz, status: 500);
    final manager = PackManager(
      store: PackStore(root: root),
      downloader: PackDownloader(get: server.http, directory: root),
      catalogUrl: Uri.parse('https://bixel-studio.pages.dev/packs/index.json'),
      catalogFetch: FakeCatalog(
        catalogWith(gz: pack.gz, sha: pack.sha, unpackedBytes: pack.dbBytes),
      ).fetch,
    );
    await manager.refresh();
    await manager.install('tafsir-saadi');
    final state = manager.stateOf('tafsir-saadi')!;
    expect(state.status, PackStatus.failed);
    expect(state.message, isNotNull);
    expect(manager.installedFiles(PackKind.tafsir), isEmpty);
    manager.dispose();
  });
}
