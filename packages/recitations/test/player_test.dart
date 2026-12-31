import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

import 'fakes.dart';

void main() {
  late Directory root;
  late FakeCatalogue catalogue;
  late FakePlayer player;
  late RecitationDownloads downloads;
  late RecitationPlayerController controller;

  final reciter = kReciters.first;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sakina-player-');
    catalogue = FakeCatalogue();
    player = FakePlayer();
    downloads = RecitationDownloads(
      root: root,
      downloader: FakeDownloader(),
      catalogue: catalogue,
    );
    await downloads.load();
    controller = RecitationPlayerController(
      catalogue: catalogue,
      player: player,
      downloads: downloads,
    );
  });

  tearDown(() async {
    controller.dispose();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('a sura that is not downloaded streams from the network', () async {
    await controller.open(reciter, 1);

    expect(controller.status, RecitationPlayback.playing);
    expect(controller.fromFile, isFalse);
    expect(controller.surah, 1);
    expect(controller.reciter?.code, reciter.code);
    expect(
      player.loadedUrl,
      'https://cdn.example/abdulbasit-abdulsamad_r3/001.mp3',
    );
    expect(controller.message, isNull);
    expect(controller.duration, const Duration(minutes: 1));
  });

  test('a downloaded sura plays from the file, without asking again', () async {
    await downloads.download(reciter, 2);
    final callsBefore = catalogue.surahCalls;

    await controller.open(reciter, 2);

    expect(controller.fromFile, isTrue);
    expect(player.loadedUrl, startsWith('file://'));
    expect(player.loadedUrl, endsWith('/002.mp3'));
    expect(
      catalogue.surahCalls,
      callsBefore,
      reason: 'the catalogue is not asked for a file that is on the device',
    );
  });

  test(
    'offline with nothing downloaded is a clear line, not a crash',
    () async {
      catalogue.fail = true;

      await controller.open(reciter, 3);

      expect(controller.status, RecitationPlayback.error);
      expect(
        controller.message,
        'مفيش نت والسورة دي مش منزّلة. نزّلها أول ما يرجع الاتصال.',
      );
      expect(player.loadedUrl, isNull);
    },
  );

  test('a downloaded sura still plays when the catalogue is offline', () async {
    await downloads.download(reciter, 4);
    catalogue.fail = true;

    await controller.open(reciter, 4);

    expect(controller.status, RecitationPlayback.playing);
    expect(controller.fromFile, isTrue);
  });

  test('a downloaded file that will not open says which file to fix', () async {
    await downloads.download(reciter, 5);
    player.loadError = StateError('unsupported');

    await controller.open(reciter, 5);

    expect(controller.status, RecitationPlayback.error);
    expect(controller.message, 'الملف المنزّل مش مقروء. امسحه ونزّله تاني.');
  });

  test('the next button moves to the following sura', () async {
    await controller.open(reciter, 1);

    await controller.next();

    expect(controller.surah, 2);
    expect(player.loadedUrl, endsWith('/002.mp3'));
  });

  test('next stops at the end of the mushaf', () async {
    await controller.open(reciter, 114);
    final loaded = player.loadedUrl;

    await controller.next();

    expect(controller.surah, 114);
    expect(player.loadedUrl, loaded);
  });

  test('play and pause follow the reader, not the platform', () async {
    await controller.open(reciter, 1);
    expect(controller.isPlaying, isTrue);

    await controller.toggle();
    expect(controller.status, RecitationPlayback.paused);

    await controller.toggle();
    expect(controller.status, RecitationPlayback.playing);
  });

  test('the playhead follows the position stream', () async {
    await controller.open(reciter, 1);

    player.positions.add(const Duration(seconds: 30));
    await Future<void>.delayed(Duration.zero);

    expect(controller.position, const Duration(seconds: 30));
  });

  test('seeking asks the player for that spot', () async {
    await controller.open(reciter, 1);

    await controller.seek(const Duration(seconds: 12));

    expect(player.seeks, <Duration>[const Duration(seconds: 12)]);
    expect(controller.position, const Duration(seconds: 12));
  });

  test('the end of a sura is a message, and play starts it again', () async {
    await controller.open(reciter, 1);

    player.completed.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(controller.status, RecitationPlayback.paused);
    expect(controller.message, 'خلصت السورة');

    await controller.toggle();
    expect(controller.status, RecitationPlayback.playing);
    expect(controller.message, isNull);
  });

  test('stop resets the bar', () async {
    await controller.open(reciter, 1);

    await controller.stop();

    expect(player.stopped, isTrue);
    expect(controller.status, RecitationPlayback.idle);
    expect(controller.position, Duration.zero);
    expect(controller.message, isNull);
  });
}
