import 'dart:async';

import 'package:flutter/foundation.dart';

import 'catalogue.dart';
import 'downloads.dart';
import 'model.dart';

/// Plays one audio file. Abstract so the controller can be tested without a
/// device, and so a platform with no audio plugin can pass a player that
/// reports itself unavailable.
abstract class RecitationAudioPlayer {
  /// Load [url] (a remote URL or a local `file://` URI) and stop there.
  Future<void> load(String url);

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);

  /// The playhead, as the platform reports it.
  Stream<Duration> get positionStream;

  /// The file's length once it is known, or null while it is not.
  Stream<Duration?> get durationStream;

  /// True while audio is actually playing.
  Stream<bool> get playingStream;

  /// Fires when the file reaches its end.
  Stream<void> get completedStream;

  Future<void> dispose();
}

enum RecitationPlayback { idle, loading, playing, paused, error }

/// Drives one recitation: which sura of which reciter, from where, and how
/// far it has got.
///
/// The rule the section promises: a sura that is on the device plays from
/// the file, and only a sura that is not downloaded goes to the network.
/// A sura that is neither downloaded nor reachable ends as a line of text in
/// [message], never as an exception out of a build.
class RecitationPlayerController extends ChangeNotifier {
  RecitationPlayerController({
    required this.catalogue,
    required this.player,
    required this.downloads,
    this.reciter,
  }) {
    _positionSub = player.positionStream.listen((position) {
      if (position == _position) return;
      _position = position;
      notifyListeners();
    });
    _durationSub = player.durationStream.listen((duration) {
      if (duration == null || duration == _duration) return;
      _duration = duration;
      notifyListeners();
    });
    _playingSub = player.playingStream.listen((playing) {
      if (!playing && _status == RecitationPlayback.playing) {
        _status = RecitationPlayback.paused;
        notifyListeners();
      }
    });
    _completedSub = player.completedStream.listen((_) {
      _finished = true;
      _status = RecitationPlayback.paused;
      _message = 'خلصت السورة';
      _position = _duration ?? _position;
      notifyListeners();
    });
  }

  final RecitationCatalogue catalogue;
  final RecitationAudioPlayer player;
  final RecitationDownloads downloads;

  /// The reciter the reader picked. Set by [open].
  Reciter? reciter;

  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration?> _durationSub;
  late final StreamSubscription<bool> _playingSub;
  late final StreamSubscription<void> _completedSub;

  RecitationPlayback _status = RecitationPlayback.idle;
  int? _surah;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _fromFile = false;
  bool _finished = false;
  String? _message;

  int? get surah => _surah;
  RecitationPlayback get status => _status;
  Duration get position => _position;
  Duration? get duration => _duration;

  /// Whether the audio playing now comes from a downloaded file.
  bool get fromFile => _fromFile;

  /// A line for the reader: an error, or the end of the sura. Null when
  /// everything is fine.
  String? get message => _message;

  bool get isPlaying => _status == RecitationPlayback.playing;
  bool get isBusy => _status == RecitationPlayback.loading;
  bool get hasSurah => _surah != null;

  /// Play [surah] of [reciter]. The file on disk wins over the network.
  Future<void> open(Reciter reciter, int surah) async {
    this.reciter = reciter;
    _surah = surah;
    _finished = false;
    _message = null;
    _position = Duration.zero;
    _duration = null;
    _status = RecitationPlayback.loading;
    notifyListeners();

    final local = downloads.fileFor(reciter.recitationCode, surah);
    _fromFile = local != null;
    try {
      if (local != null) {
        await player.load(local.uri.toString());
      } else {
        final audio = await catalogue.surahs(reciter.recitationCode);
        SurahAudio? entry;
        for (final candidate in audio) {
          if (candidate.surah == surah) {
            entry = candidate;
            break;
          }
        }
        if (entry == null) {
          throw RecitationUnavailable('مفيش تلاوة للسورة دي عند القارئ ده');
        }
        if (entry.duration > Duration.zero) _duration = entry.duration;
        await player.load(entry.url);
      }
      await player.play();
      _status = RecitationPlayback.playing;
      notifyListeners();
    } on RecitationUnavailable catch (error) {
      _fail(
        error.offline && local == null
            ? 'مفيش نت والسورة دي مش منزّلة. نزّلها أول ما يرجع الاتصال.'
            : error.message,
      );
    } on Object {
      _fail(
        local == null
            ? 'مفيش نت والسورة دي مش منزّلة. نزّلها أول ما يرجع الاتصال.'
            : 'الملف المنزّل مش مقروء. امسحه ونزّله تاني.',
      );
    }
  }

  /// Play or pause whatever is loaded, or start the selected sura again after
  /// it finished.
  Future<void> toggle() async {
    final reciter = this.reciter;
    final surah = _surah;
    if (reciter == null || surah == null) return;
    if (_status == RecitationPlayback.playing) {
      await pause();
      return;
    }
    if (_finished || _status == RecitationPlayback.error) {
      await open(reciter, surah);
      return;
    }
    try {
      await player.play();
      _status = RecitationPlayback.playing;
      _message = null;
      notifyListeners();
    } on Object {
      _fail('مش قادر أشغّل الصوت دلوقتي.');
    }
  }

  Future<void> pause() async {
    try {
      await player.pause();
    } on Object {
      // The platform said no; the state below still reflects the reader's
      // intent, and the next play re-reads the real state.
    }
    if (_status == RecitationPlayback.playing) {
      _status = RecitationPlayback.paused;
      notifyListeners();
    }
  }

  /// The next sura of the same reciter, played from wherever it lives.
  Future<void> next() async {
    final reciter = this.reciter;
    final surah = _surah;
    if (reciter == null || surah == null || surah >= 114) return;
    await open(reciter, surah + 1);
  }

  Future<void> seek(Duration position) async {
    if (_status == RecitationPlayback.idle) return;
    final target = position < Duration.zero ? Duration.zero : position;
    try {
      await player.seek(target);
      _position = target;
      _finished = false;
      if (_message == 'خلصت السورة') _message = null;
      notifyListeners();
    } on Object {
      _fail('مش قادر أحدّد مكان التشغيل.');
    }
  }

  Future<void> stop() async {
    try {
      await player.stop();
    } on Object {
      // Nothing to recover: the state below is the reset the reader asked for.
    }
    _status = RecitationPlayback.idle;
    _position = Duration.zero;
    _duration = null;
    _message = null;
    _finished = false;
    notifyListeners();
  }

  void _fail(String message) {
    _status = RecitationPlayback.error;
    _message = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSub.cancel();
    _durationSub.cancel();
    _playingSub.cancel();
    _completedSub.cancel();
    player.dispose();
    super.dispose();
  }
}
