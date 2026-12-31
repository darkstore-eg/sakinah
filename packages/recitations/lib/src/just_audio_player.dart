import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'player.dart';

/// The real player: just_audio over the platform's own decoder.
///
/// It plays a remote URL straight from MP3Quran's hosts, and a `file://` URI
/// from the device when the sura was downloaded. Nothing is rehosted.
class JustAudioRecitationPlayer implements RecitationAudioPlayer {
  JustAudioRecitationPlayer({AudioPlayer? player})
    : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> load(String url) async {
    await _player.setUrl(url);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<void> get completedStream => _player.processingStateStream.where(
    (state) => state == ProcessingState.completed,
  );

  @override
  Future<void> dispose() => _player.dispose();
}
