import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'recitation.dart';

/// The real player: just_audio over the platform's own decoder.
///
/// It streams straight from MP3Quran's hosts; nothing is downloaded or
/// rehosted, and the app keeps no copy of the audio.
class JustAudioRecitationPlayer implements RecitationPlayer {
  JustAudioRecitationPlayer({AudioPlayer? player})
    : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> load(String url, {Duration startAt = Duration.zero}) async {
    await _player.setUrl(url, initialPosition: startAt);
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
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<void> get completedStream => _player.processingStateStream.where(
    (state) => state == ProcessingState.completed,
  );

  @override
  Future<void> dispose() => _player.dispose();
}
