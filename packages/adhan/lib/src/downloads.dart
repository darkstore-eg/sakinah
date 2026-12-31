/// The full adhan recordings, hosted outside the APK.
///
/// A full recording is two to three megabytes, and eighteen of them in the
/// APK would be a download nobody on mobile data would forgive. Each one is
/// fetched once, when the user first picks that reciter with «الأذان كامل»,
/// checked against the byte count and the sha256 below, and then played from
/// the app's own directory forever after.
///
/// The host does not support Range and does not promise a content-length, so
/// the whole file is fetched in one request and judged on what arrived, not
/// on a header.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'store.dart';

const adhanFullAudioBase = 'https://bixel-studio.pages.dev/adhan/';

/// One full recording: which file, how big, and the hash it must match.
final class AdhanFullAudio {
  const AdhanFullAudio({
    required this.id,
    required this.bytes,
    required this.sha256,
  });

  /// The file name on the host, without `.mp3`.
  final String id;
  final int bytes;
  final String sha256;

  String get url => '$adhanFullAudioBase$id.mp3';
}

/// The recitations that have a full recording, keyed by [AdhanSound.id].
const adhanFullAudios = <String, AdhanFullAudio>{
  'full': AdhanFullAudio(
    id: 'aqib',
    bytes: 1448294,
    sha256: '0faa59e2028bbb2f60a670b53ec89ffcf628f3c195b43fb41d9bdbc99000c1b3',
  ),
  'asim_javed': AdhanFullAudio(
    id: 'asim_javed',
    bytes: 741383,
    sha256: '6f3f71188ede37936062a72e15753bb997e72b659eb61cc69a68b3cbf654f55c',
  ),
  'andrewler': AdhanFullAudio(
    id: 'andrewler',
    bytes: 2936625,
    sha256: 'f74f967a688168cfe097b52ba0eaec2d1396508067eb13d1d0a617ee638f35d9',
  ),
  'hassan2': AdhanFullAudio(
    id: 'hassan2',
    bytes: 2812073,
    sha256: 'f52e5dc2de1e503c673a426b8aeecadd750dacdd15f3831f11ca9908b5e2c542',
  ),
  'ali_mulla': AdhanFullAudio(
    id: 'ali_mulla',
    bytes: 3282333,
    sha256: 'e09223fb473439c9a0f87753ab726425b0ec8f26f2359e6a51cbb761a16a2c3a',
  ),
  'farouk': AdhanFullAudio(
    id: 'farouk',
    bytes: 2989495,
    sha256: 'bb0e2e8a98ca3db5be303ef0fae93a5bb124bfdddd8290568a881dca6e58f708',
  ),
  'rifat': AdhanFullAudio(
    id: 'rifat',
    bytes: 1283553,
    sha256: '9c7a5d4c3138b9b3e4339bf231bd207218970941710fa7150bba935d0d0380b1',
  ),
};

/// Fetches a file. The seam exists so the tests never touch the network.
abstract interface class AdhanDownloader {
  /// The bytes, or null when the request failed.
  Future<Uint8List?> fetch(
    String url, {
    void Function(int received)? onProgress,
  });
}

final class HttpAdhanDownloader implements AdhanDownloader {
  const HttpAdhanDownloader();

  @override
  Future<Uint8List?> fetch(
    String url, {
    void Function(int received)? onProgress,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
        onProgress?.call(builder.length);
      }
      return builder.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

/// Returns whatever it was told to, for the tests.
final class FakeAdhanDownloader implements AdhanDownloader {
  FakeAdhanDownloader({this.bytes});

  Uint8List? bytes;
  int calls = 0;
  String? lastUrl;

  @override
  Future<Uint8List?> fetch(
    String url, {
    void Function(int received)? onProgress,
  }) async {
    calls++;
    lastUrl = url;
    final data = bytes;
    if (data == null) return null;
    onProgress?.call(data.length);
    return data;
  }
}

/// Remembers which full recordings are already on the device.
///
/// One key per recitation, so a failed save never takes the others with it.
final class FullAudioStore {
  FullAudioStore({
    required this.store,
    this.prefix = 'sakina.adhan.full.',
  });

  final KeyValueStore store;
  final String prefix;

  String keyFor(String soundId) => '$prefix$soundId';

  Future<String?> read(String soundId) => store.read(keyFor(soundId));

  Future<void> save(String soundId, String path) =>
      store.write(keyFor(soundId), path);

  Future<void> clear(String soundId) => store.remove(keyFor(soundId));
}

/// The sha256 of a whole file, as lowercase hex.
String sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();
