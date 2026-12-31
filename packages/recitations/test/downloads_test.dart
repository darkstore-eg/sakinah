import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

import 'fakes.dart';

void main() {
  late Directory root;
  late FakeCatalogue catalogue;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sakina-recitations-');
    catalogue = FakeCatalogue();
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  RecitationDownloads build({FileDownloader? downloader}) =>
      RecitationDownloads(
        root: root,
        downloader: downloader ?? FakeDownloader(),
        catalogue: catalogue,
      );

  final reciter = kReciters.first;

  test('a download lands on disk and is recorded', () async {
    final downloads = build();
    await downloads.load();
    expect(downloads.isDownloaded(reciter.recitationCode, 36), isFalse);

    await downloads.download(reciter, 36);

    expect(downloads.isDownloaded(reciter.recitationCode, 36), isTrue);
    expect(downloads.bytesFor(reciter.recitationCode, 36), 4096);
    final file = downloads.fileFor(reciter.recitationCode, 36);
    expect(file, isNotNull);
    expect(await file!.exists(), isTrue);
    expect(file.path, endsWith('/036.mp3'));
    expect(downloads.count, 1);
    expect(downloads.totalBytes, 4096);
    expect(downloads.progressFor(reciter.recitationCode, 36), isNull);
    expect(downloads.errorFor(reciter.recitationCode, 36), isNull);
  });

  test('the index survives a restart, and a missing file is dropped', () async {
    final first = build();
    await first.load();
    await first.download(reciter, 1);
    await first.download(reciter, 2);
    expect(first.count, 2);

    final second = build();
    await second.load();
    expect(second.isDownloaded(reciter.recitationCode, 1), isTrue);
    expect(second.isDownloaded(reciter.recitationCode, 2), isTrue);

    // A file the reader deleted outside the app must not be offered.
    await second.fileFor(reciter.recitationCode, 2)!.delete();
    final third = build();
    await third.load();
    expect(third.isDownloaded(reciter.recitationCode, 1), isTrue);
    expect(third.isDownloaded(reciter.recitationCode, 2), isFalse);
    expect(third.count, 1);
  });

  test('a corrupt index is empty, not a crash', () async {
    await File('${root.path}/downloads.json').writeAsString('{not json');
    final downloads = build();
    await downloads.load();
    expect(downloads.isEmpty, isTrue);
  });

  test('deleting one sura removes the file and the record', () async {
    final downloads = build();
    await downloads.load();
    await downloads.download(reciter, 1);
    final file = downloads.fileFor(reciter.recitationCode, 1)!;

    await downloads.delete(reciter.recitationCode, 1);

    expect(await file.exists(), isFalse);
    expect(downloads.isDownloaded(reciter.recitationCode, 1), isFalse);
    expect(downloads.count, 0);

    final reopened = build();
    await reopened.load();
    expect(reopened.isEmpty, isTrue);
  });

  test('clearing every download empties the folder and the index', () async {
    final downloads = build();
    await downloads.load();
    await downloads.download(reciter, 1);
    await downloads.download(reciter, 2);
    await downloads.download(kReciters[3], 1);
    expect(downloads.count, 3);

    await downloads.deleteAll();

    expect(downloads.count, 0);
    expect(downloads.totalBytes, 0);
    final left = await root
        .list()
        .where((entity) => entity.path.endsWith('.mp3'))
        .toList();
    expect(left, isEmpty);
  });

  test('a failed download leaves no file behind and says so', () async {
    final downloads = build(
      downloader: FakeDownloader(failWith: StateError('connection reset')),
    );
    await downloads.load();

    await downloads.download(reciter, 5);

    expect(downloads.isDownloaded(reciter.recitationCode, 5), isFalse);
    expect(downloads.errorFor(reciter.recitationCode, 5), isNotNull);
    expect(downloads.progressFor(reciter.recitationCode, 5), isNull);
    final leftovers = await root
        .list(recursive: true)
        .where((entity) => entity.path.endsWith('.part'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('offline at download time is a message, not an exception', () async {
    catalogue.fail = true;
    final downloads = build();
    await downloads.load();

    await downloads.download(reciter, 7);

    expect(downloads.isDownloaded(reciter.recitationCode, 7), isFalse);
    expect(
      downloads.errorFor(reciter.recitationCode, 7),
      'مفيش اتصال بخدمة التلاوات',
    );
  });

  test('cancelling mid-transfer leaves nothing behind', () async {
    final downloads = build(downloader: FakeDownloader(cancelMidway: true));
    await downloads.load();

    final pending = downloads.download(reciter, 3);
    expect(
      downloads.progressFor(reciter.recitationCode, 3),
      isNotNull,
      reason: 'the row shows progress while the bytes arrive',
    );
    await pending;

    expect(downloads.isDownloaded(reciter.recitationCode, 3), isFalse);
    expect(downloads.errorFor(reciter.recitationCode, 3), isNull);
    expect(downloads.progressFor(reciter.recitationCode, 3), isNull);
    final leftovers = await root
        .list(recursive: true)
        .where((entity) => entity.path.endsWith('.part'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('the index file is JSON with one entry per sura', () async {
    final downloads = build();
    await downloads.load();
    await downloads.download(reciter, 1);

    final raw = await File('${root.path}/downloads.json').readAsString();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    expect(decoded['version'], 1);
    final entries = decoded['entries'] as List<dynamic>;
    expect(entries, hasLength(1));
    expect(entries.single, <String, dynamic>{
      'recitation': reciter.recitationCode,
      'surah': 1,
      'bytes': 4096,
    });
  });
}
