/// Recording the user's own adhan, and hearing it back.
///
/// The recorder is the platform's own (`MediaRecorder` through the app's
/// method channel) rather than an audio package: the app records one short
/// clip and plays it back, and a channel keeps the dependency list honest.
/// Everything above this interface is testable without a microphone.
library;

import 'package:flutter/services.dart';

/// The channel the app answers. The recording itself never leaves the
/// device: it is written to the app's own files directory.
const adhanRecorderChannel = 'com.sakina.sakina_mobile/adhan_recorder';

abstract interface class AdhanRecorder {
  /// Whether the OS currently lets this app record.
  Future<bool> micAllowed();

  /// Asks the OS. Returns whether recording is allowed afterwards.
  Future<bool> requestMic();

  /// Starts recording. Returns the path it is writing to, or null when the
  /// microphone is not allowed.
  Future<String?> start();

  /// Stops and returns the finished file's path, or null when nothing was
  /// being recorded.
  Future<String?> stop();

  Future<void> play(String path);

  Future<void> stopPlayback();

  Future<void> delete(String path);

  /// Plays a bundled sound from `res/raw`, for the in-app preview.
  Future<void> playRaw(String name);

  /// Opens the system picker for an audio file. Null when the user backed
  /// out or the picker is not available.
  Future<PickedAudio?> pickAudio();

  /// Copies a picked file into the app's own directory and returns its new
  /// path: the original may be deleted by the user at any time.
  Future<String?> copyToAdhan(String path);

  /// Opens the app's own settings, which is where a refused microphone is
  /// turned back on.
  Future<void> openAppSettings();
}

/// A file the user picked, before it is validated and copied.
final class PickedAudio {
  const PickedAudio({
    required this.name,
    required this.bytes,
    required this.path,
  });

  final String name;
  final int bytes;
  final String path;
}

/// The real recorder: one method channel, no audio dependency.
final class PlatformAdhanRecorder implements AdhanRecorder {
  PlatformAdhanRecorder({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(adhanRecorderChannel);

  final MethodChannel _channel;

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      // Tests and any platform without the channel.
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> micAllowed() async => await _call<bool>('micAllowed') ?? false;

  @override
  Future<bool> requestMic() async => await _call<bool>('requestMic') ?? false;

  @override
  Future<String?> start() => _call<String>('start');

  @override
  Future<String?> stop() => _call<String>('stop');

  @override
  Future<void> play(String path) async => _call<bool>('play', {'path': path});

  @override
  Future<void> stopPlayback() async => _call<bool>('stopPlayback');

  @override
  Future<void> delete(String path) async =>
      _call<bool>('delete', {'path': path});

  @override
  Future<void> playRaw(String name) async =>
      _call<bool>('playRaw', {'name': name});

  @override
  Future<PickedAudio?> pickAudio() async {
    final raw = await _call<Map<Object?, Object?>>('pickAudio');
    if (raw == null) return null;
    final name = raw['name'];
    final size = raw['size'];
    final path = raw['path'];
    if (name is! String || path is! String) return null;
    return PickedAudio(name: name, bytes: size is int ? size : 0, path: path);
  }

  @override
  Future<String?> copyToAdhan(String path) =>
      _call<String>('copyToAdhan', {'path': path});

  @override
  Future<void> openAppSettings() async => _call<bool>('appSettings');
}

/// Records nothing, plays nothing. Used by the tests and by any platform
/// where the recorder is not wired yet, so the rest of the app behaves the
/// same.
final class FakeAdhanRecorder implements AdhanRecorder {
  FakeAdhanRecorder({
    this.mic = true,
    this.grantOnRequest = true,
    this.path = 'test/rec_1.m4a',
  });

  bool mic;
  bool grantOnRequest;
  String path;

  int requests = 0;
  int started = 0;
  int stopped = 0;
  String? playing;
  final List<String> deleted = <String>[];

  /// What [pickAudio] returns, and where [copyToAdhan] puts it.
  PickedAudio? picked;
  String copiedTo = 'test/import_1.mp3';
  String? playedRaw;

  @override
  Future<bool> micAllowed() async => mic;

  @override
  Future<bool> requestMic() async {
    requests++;
    if (grantOnRequest) mic = true;
    return mic;
  }

  @override
  Future<String?> start() async {
    if (!mic) return null;
    started++;
    return path;
  }

  @override
  Future<String?> stop() async {
    stopped++;
    return mic ? path : null;
  }

  @override
  Future<void> play(String path) async => playing = path;

  /// How many times playback was stopped: what the preview tests look at.
  int stops = 0;

  @override
  Future<void> stopPlayback() async {
    stops++;
    playing = null;
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);

  @override
  Future<void> playRaw(String name) async => playedRaw = name;

  @override
  Future<PickedAudio?> pickAudio() async => picked;

  @override
  Future<String?> copyToAdhan(String path) async =>
      picked == null ? null : copiedTo;

  int settingsOpened = 0;

  @override
  Future<void> openAppSettings() async => settingsOpened++;
}
