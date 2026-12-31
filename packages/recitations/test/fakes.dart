import 'dart:async';
import 'dart:io';

import 'package:sakina_recitations/sakina_recitations.dart';

/// A catalogue that answers from memory, so no test touches the network.
class FakeCatalogue implements RecitationCatalogue {
  FakeCatalogue({this.fail = false, this.size = 4096});

  /// When true, every request fails the way an offline phone fails.
  bool fail;

  /// What the host reports as the file size. Null means it does not say.
  int? size;

  int surahCalls = 0;
  int sizeCalls = 0;

  @override
  Future<List<SurahAudio>> surahs(String recitationCode) async {
    surahCalls++;
    if (fail) {
      throw RecitationUnavailable('مفيش اتصال بخدمة التلاوات', offline: true);
    }
    return <SurahAudio>[
      for (var surah = 1; surah <= 114; surah++)
        SurahAudio(
          surah: surah,
          url:
              'https://cdn.example/${recitationCode.replaceAll('/', '_')}/'
              '${surah.toString().padLeft(3, '0')}.mp3',
          duration: const Duration(minutes: 1),
        ),
    ];
  }

  @override
  Future<int?> sizeOf(String url) async {
    sizeCalls++;
    if (fail) return null;
    return size;
  }
}

/// A downloader that writes bytes to disk without a socket.
class FakeDownloader implements FileDownloader {
  FakeDownloader({this.bytes = 4096, this.failWith, this.cancelMidway = false});

  final int bytes;

  /// Thrown after the bytes are written, to exercise the failure path.
  Object? failWith;

  /// Throw [DownloadCancelled] after half the bytes, like a reader tapping
  /// the cancel button mid-transfer.
  bool cancelMidway;

  final List<String> calls = <String>[];

  @override
  Future<int?> contentLength(Uri url) async => bytes;

  @override
  Future<void> download(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() cancelled,
  }) async {
    calls.add(url.toString());
    await target.parent.create(recursive: true);
    if (cancelMidway) {
      target.writeAsBytesSync(List<int>.filled(bytes ~/ 2, 1));
      onProgress(bytes ~/ 2, bytes);
      throw DownloadCancelled();
    }
    target.writeAsBytesSync(List<int>.filled(bytes, 1));
    onProgress(bytes, bytes);
    if (failWith != null) throw failWith!;
  }
}

/// A player with no device behind it: the test drives the streams.
class FakePlayer implements RecitationAudioPlayer {
  final StreamController<Duration> positions =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> durations =
      StreamController<Duration?>.broadcast();
  final StreamController<bool> playing = StreamController<bool>.broadcast();
  final StreamController<void> completed = StreamController<void>.broadcast();

  String? loadedUrl;
  final List<Duration> seeks = <Duration>[];
  bool stopped = false;
  bool disposed = false;

  /// When set, [load] throws it: an offline phone, or a file that will not
  /// open.
  Object? loadError;

  @override
  Future<void> load(String url) async {
    if (loadError != null) throw loadError!;
    loadedUrl = url;
  }

  @override
  Future<void> play() async => playing.add(true);

  @override
  Future<void> pause() async => playing.add(false);

  @override
  Future<void> stop() async => stopped = true;

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Stream<Duration?> get durationStream => durations.stream;

  @override
  Stream<bool> get playingStream => playing.stream;

  @override
  Stream<void> get completedStream => completed.stream;

  @override
  Future<void> dispose() async => disposed = true;
}
