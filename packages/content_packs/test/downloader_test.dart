import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';

import 'fakes.dart';

PackEntry entryFor(
  List<int> bytes, {
  int? size,
  String? sha,
  String name = 'tafsir-saadi.db.gz',
}) => PackEntry(
  id: 'tafsir-saadi',
  nameAr: 'تفسير السعدي',
  descriptionAr: '',
  version: '1.0.0',
  url: Uri.parse('https://bixel-studio.pages.dev/packs/$name'),
  sizeBytes: size ?? bytes.length,
  sha256: sha ?? sha256OfBytes(bytes),
  kind: PackKind.tafsir,
  format: PackFormat.sqliteGzip,
);

void main() {
  late Directory directory;

  setUp(() => directory = tempDirectory('download'));
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  PackDownloader downloaderFor(FakePackServer server) =>
      PackDownloader(get: server.http, directory: directory);

  test(
    'downloads the file, reports progress, and keeps it when it checks',
    () async {
      final bytes = List<int>.generate(500, (index) => index % 251);
      final server = FakePackServer(bytes, chunkSize: 100);
      final progress = <int>[];
      final file = await downloaderFor(server).download(
        entryFor(bytes),
        onProgress: (received, total) {
          expect(total, bytes.length);
          progress.add(received);
        },
      );
      expect(file.lengthSync(), bytes.length);
      expect(file.path.endsWith('tafsir-saadi.part'), isTrue);
      expect(progress.first, 0);
      expect(progress.last, bytes.length);
      // One report per chunk, and none out of order.
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i] >= progress[i - 1], isTrue);
      }
      expect(server.requests.single.fromByte, isNull);
    },
  );

  test(
    'a dropped connection keeps the part and the retry resumes it',
    () async {
      final bytes = List<int>.generate(500, (index) => index % 251);
      final entry = entryFor(bytes);
      final dropped = FakePackServer(bytes, chunkSize: 100, dropAfter: 200);
      await expectLater(
        downloaderFor(dropped).download(entry),
        throwsA(
          isA<PackException>().having(
            (error) => error.problem,
            'problem',
            PackProblem.offline,
          ),
        ),
      );
      final part = File('${directory.path}/tafsir-saadi.part');
      expect(part.existsSync(), isTrue);
      expect(part.lengthSync(), 200);

      final resumed = FakePackServer(bytes, chunkSize: 100);
      final file = await downloaderFor(resumed).download(entry);
      // The second request asks for the rest, not for the whole file.
      expect(resumed.requests.single.fromByte, 200);
      expect(file.lengthSync(), bytes.length);
      expect(await sha256OfFile(file), entry.sha256);
    },
  );

  test('a server that ignores the range is not appended to the part', () async {
    final bytes = List<int>.generate(300, (index) => index % 251);
    final entry = entryFor(bytes);
    File('${directory.path}/tafsir-saadi.part')
        .writeAsBytesSync(bytes.sublist(0, 100));
    final server = FakePackServer(bytes, chunkSize: 100, honourRange: false);
    final file = await downloaderFor(server).download(entry);
    expect(file.lengthSync(), bytes.length);
    expect(await sha256OfFile(file), entry.sha256);
  });

  test('a file that is not the right bytes is deleted, not kept', () async {
    final bytes = List<int>.generate(200, (index) => index);
    final entry = entryFor(bytes, sha: 'a' * 64);
    final server = FakePackServer(bytes);
    await expectLater(
      downloaderFor(server).download(entry),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.checksumMismatch,
        ),
      ),
    );
    expect(File('${directory.path}/tafsir-saadi.part').existsSync(), isFalse);
  });

  test('a file that is not the right size fails before the digest', () async {
    final bytes = List<int>.generate(200, (index) => index);
    final entry = entryFor(bytes, size: 300);
    final server = FakePackServer(bytes);
    await expectLater(
      downloaderFor(server).download(entry),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.sizeMismatch,
        ),
      ),
    );
  });

  test('more bytes than the catalog promised is refused at once', () async {
    final bytes = List<int>.generate(200, (index) => index);
    final entry = entryFor(bytes, size: 100);
    final server = FakePackServer(bytes, chunkSize: 50);
    await expectLater(
      downloaderFor(server).download(entry),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.tooLarge,
        ),
      ),
    );
    expect(File('${directory.path}/tafsir-saadi.part').existsSync(), isFalse);
  });

  test('cancelling stops it and keeps what landed', () async {
    final bytes = List<int>.generate(1000, (index) => index % 251);
    final entry = entryFor(bytes);
    final server = FakePackServer(bytes, chunkSize: 100);
    var seen = 0;
    await expectLater(
      downloaderFor(server).download(
        entry,
        isCancelled: () => seen > 200,
        onProgress: (received, _) => seen = received,
      ),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.cancelled,
        ),
      ),
    );
    final part = File('${directory.path}/tafsir-saadi.part');
    expect(part.existsSync(), isTrue);
    expect(part.lengthSync(), greaterThan(0));
    expect(part.lengthSync(), lessThan(bytes.length));
  });

  test('a 404 says the file is not on the server', () async {
    final bytes = List<int>.generate(100, (index) => index);
    final server = FakePackServer(bytes, status: 404);
    await expectLater(
      downloaderFor(server).download(entryFor(bytes)),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.httpStatus,
        ),
      ),
    );
  });

  test('an unreachable server is a connection problem, not a crash', () async {
    final bytes = List<int>.generate(100, (index) => index);
    final downloader = PackDownloader(
      get: (url, {fromByte}) async => throw const SocketException('offline'),
      directory: directory,
    );
    await expectLater(
      downloader.download(entryFor(bytes)),
      throwsA(
        isA<PackException>().having(
          (error) => error.problem,
          'problem',
          PackProblem.offline,
        ),
      ),
    );
  });
}
