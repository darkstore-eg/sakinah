import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_hadith/io.dart';
import 'package:sakina_hadith/sakina_hadith.dart';

import 'fixtures/test_data.dart';

void main() {
  group('install and replace', () {
    test('installs a dataset and loads it back', () async {
      final store = MemoryDatasetStore();
      final installer = HadithInstaller(store);
      expect(await loadHadithDataset(store), isA<HadithLoadEmpty>());

      final result = await installer.install(testDatasetJson());
      expect(result.replaced, isFalse);
      expect(result.dataset.version, const DatasetVersion(1, 0, 0));

      final loaded = await loadHadithDataset(store);
      expect(loaded, isA<HadithLoadReady>());
      expect((loaded as HadithLoadReady).dataset.hadiths, hasLength(5));
    });

    test('replaces wholesale: the old records are gone', () async {
      final store = MemoryDatasetStore();
      final installer = HadithInstaller(store);
      await installer.install(testDatasetJson());
      await installer.install(
        testDatasetJson(
          datasetVersion: '2.0.0',
          records: [
            testRecord(id: 'test:99', url: 'https://example.test/hadith/99'),
          ],
          curatedIds: const [],
        ),
      );
      final loaded = await loadHadithDataset(store) as HadithLoadReady;
      expect(loaded.dataset.version, const DatasetVersion(2, 0, 0));
      expect(loaded.dataset.hadiths.map((h) => h.id), ['test:99']);
      expect(loaded.dataset.byId('test:1'), isNull);
    });

    test('refuses to install an older version over a newer one', () async {
      final store = MemoryDatasetStore();
      final installer = HadithInstaller(store);
      await installer.install(testDatasetJson(datasetVersion: '1.10.0'));
      expect(
        () => installer.install(testDatasetJson(datasetVersion: '1.9.0')),
        throwsA(isA<HadithDatasetException>()),
      );
      final loaded = await loadHadithDataset(store) as HadithLoadReady;
      expect(loaded.dataset.version, const DatasetVersion(1, 10, 0));
    });

    test('a downgrade happens only when it is asked for', () async {
      final store = MemoryDatasetStore();
      final installer = HadithInstaller(store);
      await installer.install(testDatasetJson(datasetVersion: '2.0.0'));
      final result = await installer.install(
        testDatasetJson(datasetVersion: '1.0.0'),
        allowDowngrade: true,
      );
      expect(result.previousVersion, const DatasetVersion(2, 0, 0));
      expect(result.dataset.version, const DatasetVersion(1, 0, 0));
    });

    test(
      'refuses a dataset that cannot be used, and keeps the old one',
      () async {
        final store = MemoryDatasetStore();
        final installer = HadithInstaller(store);
        await installer.install(testDatasetJson());
        expect(
          () => installer.install(testDatasetJson(schemaVersion: 42)),
          throwsA(isA<HadithDatasetException>()),
        );
        final loaded = await loadHadithDataset(store) as HadithLoadReady;
        expect(loaded.dataset.hadiths, hasLength(5));
      },
    );
  });

  group('deletion', () {
    test('removes every record: the licence-ends path', () async {
      final store = MemoryDatasetStore();
      final installer = HadithInstaller(store);
      await installer.install(testDatasetJson());
      await installer.remove();
      expect(store.current, isNull);
      expect(await loadHadithDataset(store), isA<HadithLoadEmpty>());
      expect(await installer.installedVersion(), isNull);
    });

    test('is safe when nothing is installed', () async {
      final store = MemoryDatasetStore();
      await HadithInstaller(store).remove();
      expect(await loadHadithDataset(store), isA<HadithLoadEmpty>());
    });
  });

  group('a broken install is reported, not shown as empty', () {
    test('a corrupt document fails to load', () async {
      final store = MemoryDatasetStore('{ "schema_version": 1, "records": [');
      final loaded = await loadHadithDataset(store);
      expect(loaded, isA<HadithLoadFailed>());
    });

    test('a store that throws fails to load with the reason', () async {
      final loaded = await loadHadithDataset(_ThrowingStore());
      expect(loaded, isA<HadithLoadFailed>());
    });
  });

  group('file storage', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('sakina-hadith-test');
    });

    tearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    test('installs to a file, replaces it, and deletes it', () async {
      final file = File('${directory.path}/nested/dataset.json');
      final store = FileDatasetStore(file);
      final installer = HadithInstaller(store);

      await installer.install(testDatasetJson());
      expect(await file.exists(), isTrue);
      expect(await installer.installedVersion(), const DatasetVersion(1, 0, 0));

      await installer.install(testDatasetJson(datasetVersion: '1.1.0'));
      final loaded = await loadHadithDataset(store) as HadithLoadReady;
      expect(loaded.dataset.version, const DatasetVersion(1, 1, 0));

      await installer.remove();
      expect(await file.exists(), isFalse);
      expect(await loadHadithDataset(store), isA<HadithLoadEmpty>());
    });

    test('saved ids survive a round trip', () async {
      final store = FileSavedStore(File('${directory.path}/saved.txt'));
      expect(await store.load(), isEmpty);
      await store.save({'test:1', 'test:3'});
      expect(await store.load(), {'test:1', 'test:3'});
    });
  });
}

final class _ThrowingStore implements HadithDatasetStore {
  @override
  Future<void> delete() async {}

  @override
  Future<String?> read() async => throw const FileSystemException('غير متاح');

  @override
  Future<void> write(String datasetJson) async {}
}
