/// Holds the adhan switches and drives the schedule.
///
/// The UI listens to this; the app composition root owns one instance. A
/// toggle saves first (so the choice survives a restart even if the OS
/// refuses notifications), then syncs.
library;

import 'package:flutter/foundation.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'downloads.dart';
import 'importer.dart';
import 'preferences.dart';
import 'recorder.dart';
import 'scheduler.dart';

final class AdhanController extends ChangeNotifier {
  AdhanController({
    required this.preferencesStore,
    required this.scheduler,
    AdhanRecorder? recorder,
    AdhanDownloader? downloader,
    this.saveFullAudio,
    Map<String, AdhanFullAudio>? fullAudios,
  })  : recorder = recorder ?? PlatformAdhanRecorder(),
        downloader = downloader ?? const HttpAdhanDownloader(),
        fullAudios = fullAudios ?? adhanFullAudios,
        fullAudioStore = FullAudioStore(store: preferencesStore.store);

  final AdhanPreferencesStore preferencesStore;
  final AdhanScheduler scheduler;
  final AdhanRecorder recorder;
  final AdhanDownloader downloader;
  final FullAudioStore fullAudioStore;

  /// The recordings that can be fetched in full, keyed by sound id.
  final Map<String, AdhanFullAudio> fullAudios;

  /// Writes a downloaded recording into the app's own directory and returns
  /// its path. Supplied by the app, which owns the file system.
  final Future<String?> Function(String id, Uint8List bytes)? saveFullAudio;

  /// 0..1 while a full recording is downloading, null otherwise.
  double? downloadProgress;

  /// Why the last download was refused, in the words the screen shows.
  String? downloadError;

  final Map<String, String> _fullPaths = <String, String>{};

  /// The path of a full recording already on the device, if any.
  String? fullAudioPath(String soundId) => _fullPaths[soundId];

  /// Whether this recitation can ring in full, i.e. a file is hosted for it.
  bool hasFullRecording(AdhanSound sound) => fullAudios.containsKey(sound.id);

  /// True while the app is recording the user's own adhan.
  bool recording = false;

  /// True while a recording is being played back for a preview.
  bool previewing = false;

  /// Why the last import was refused, in the words the screen shows.
  String? importError;

  /// The last recording, saved locally. Null until something is recorded.
  String? get recordingPath => preferences.customRecordingId == null
      ? null
      : preferences.customRecordingId;

  AdhanPreferences preferences = const AdhanPreferences();
  AdhanSyncResult? lastResult;

  /// Why the last rebuild of the schedule threw, in the words the settings
  /// screen shows. Null once a rebuild goes through.
  ///
  /// The app swallows a notification failure so it never stops opening, and
  /// that is right: what is not right is the failure being invisible. The
  /// switches look on, the phone stays quiet, and nobody knows why.
  String? lastError;

  bool loaded = false;
  bool busy = false;

  Future<void> load() async {
    preferences = await preferencesStore.load();
    for (final id in fullAudios.keys) {
      final path = await fullAudioStore.read(id);
      if (path != null && path.isNotEmpty) _fullPaths[id] = path;
    }
    loaded = true;
    notifyListeners();
  }

  /// Fetches the full recording for a recitation, once, and keeps it.
  ///
  /// The host has no Range support, so this is one whole-file request. What
  /// arrives is judged against the byte count and the sha256, not against a
  /// header the host does not promise.
  Future<bool> ensureFull(String soundId) async {
    if (_fullPaths.containsKey(soundId)) return true;
    final audio = fullAudios[soundId];
    final save = saveFullAudio;
    if (audio == null || save == null) return false;
    downloadError = null;
    downloadProgress = 0;
    notifyListeners();
    try {
      final bytes = await downloader.fetch(
        audio.url,
        onProgress: (received) {
          final total = audio.bytes <= 0 ? 1 : audio.bytes;
          downloadProgress = (received / total).clamp(0.0, 1.0);
          notifyListeners();
        },
      );
      if (bytes == null ||
          bytes.length != audio.bytes ||
          sha256Hex(bytes) != audio.sha256) {
        downloadError = 'التنزيل مش كامل. جرّب تاني.';
        return false;
      }
      final path = await save(audio.id, bytes);
      if (path == null) {
        downloadError = 'مش قادر أحفظ الملف على الجهاز.';
        return false;
      }
      _fullPaths[soundId] = path;
      await fullAudioStore.save(soundId, path);
      return true;
    } finally {
      downloadProgress = null;
      notifyListeners();
    }
  }

  Future<AdhanSyncResult> setPrayer(
    Prayer prayer,
    bool on, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withPrayer(prayer, on);
    await preferencesStore.save(preferences);
    notifyListeners();
    // Asking for notification permission only makes sense at the moment
    // the user turns a prayer on.
    return sync(city: city, configKey: configKey, requestPermission: on);
  }

  Future<AdhanSyncResult> setAll(
    bool on, {
    required City city,
    required String configKey,
  }) async {
    preferences = preferences.withAll(on);
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey, requestPermission: on);
  }

  Future<AdhanSyncResult> sync({
    required City city,
    required String configKey,
    bool requestPermission = false,
  }) async {
    busy = true;
    notifyListeners();
    try {
      final result = await scheduler.sync(
        city: city,
        configKey: configKey,
        requestPermission: requestPermission,
        fullAudioPath: fullAudioPath(preferences.effectiveSound.id),
      );
      lastResult = result;
      lastError = null;
      return result;
    } catch (error) {
      lastError = '$error';
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> requestExactAlarms() async {
    final allowed = await scheduler.requestExactAlarms();
    notifyListeners();
    return allowed;
  }

  /// Saves the chosen sound and rebuilds the schedule on its channel.
  ///
  /// The reschedule is the point: Android keeps the sound a channel was
  /// created with, so a new sound is a new channel and every pending alert
  /// has to be posted again on it.
  Future<AdhanSyncResult> setSound(
    AdhanSound sound, {
    required City city,
    required String configKey,
  }) async {
    if (preferences.sound == sound) {
      return lastResult ?? const AdhanSyncResult(reason: 'fresh');
    }
    preferences = preferences.withSound(sound);
    if (preferences.duration == AdhanDuration.full &&
        !await ensureFull(sound.id)) {
      // No full recording on the device: ring the cut rather than nothing.
      preferences = preferences.withDuration(AdhanDuration.cut);
    }
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey);
  }

  /// Saves how long the alert rings and rebuilds the schedule.
  ///
  /// Duration is part of the channel id for the same reason the sound is:
  /// Android will not change a channel that already exists. Picking «الأذان
  /// كامل» fetches the recording first; if that fails the alert stays on the
  /// cut, because a silent adhan is worse than a short one.
  Future<AdhanSyncResult> setDuration(
    AdhanDuration next, {
    required City city,
    required String configKey,
  }) async {
    if (preferences.duration == next) {
      return lastResult ?? const AdhanSyncResult(reason: 'fresh');
    }
    preferences = preferences.withDuration(next);
    await preferencesStore.save(preferences);
    notifyListeners();
    if (next == AdhanDuration.full &&
        !await ensureFull(preferences.effectiveSound.id)) {
      preferences = preferences.withDuration(AdhanDuration.cut);
      await preferencesStore.save(preferences);
      notifyListeners();
    }
    return sync(city: city, configKey: configKey);
  }

  /// Posts one notification now, with the saved sound.
  ///
  /// Any preview playing in the app stops first: two adhans at once is not
  /// a test of anything.
  Future<void> testNotification() async {
    await stopPreview();
    await scheduler.testNotification(
      fullAudioPath: fullAudioPath(preferences.effectiveSound.id),
    );
  }

  /// Stops whatever the in-app preview is playing. Called before another
  /// preview, when the settings screen is left, and when the app goes to
  /// the background: a sound the user walked away from must not keep
  /// playing.
  Future<void> stopPreview() async {
    if (previewing) {
      previewing = false;
      notifyListeners();
    }
    await recorder.stopPlayback();
  }

  Future<bool> notificationsAllowed() => scheduler.notificationsAllowed();

  Future<bool> canScheduleExactAlarms() => scheduler.canScheduleExactAlarms();

  Future<void> openNotificationSettings() =>
      scheduler.openNotificationSettings();

  Future<void> openBatterySettings() => scheduler.openBatterySettings();

  /// The file name to show for the user's own sound: «تسجيلي ١» for a
  /// recording, the file's own name for an imported one.
  String? get customSoundLabel {
    final path = preferences.customRecordingId;
    if (path == null) return null;
    final name = path.split('/').last;
    return name.startsWith('import_') ? name.split('_').last : 'تسجيلي ١';
  }

  /// Plays the sound before it is chosen: the full recording when one ships,
  /// otherwise the cut the channel plays at prayer time.
  Future<void> previewSound(AdhanSound sound) async {
    final resource = sound.previewResource ?? sound.soundResource;
    if (resource == null) return;
    // The previous preview is stopped first: tapping another sound replaces
    // what is playing instead of stacking on top of it.
    await recorder.stopPlayback();
    previewing = true;
    notifyListeners();
    await recorder.playRaw(resource);
  }

  /// Picks an audio file, refuses what cannot work, copies it into the app
  /// and makes it the sound. Returns whether the sound changed.
  Future<bool> importAdhan({
    required City city,
    required String configKey,
  }) async {
    importError = null;
    final picked = await recorder.pickAudio();
    if (picked == null) {
      notifyListeners();
      return false;
    }
    final error = adhanImportError(name: picked.name, bytes: picked.bytes);
    if (error != null) {
      importError = error;
      notifyListeners();
      return false;
    }
    final copied = await recorder.copyToAdhan(picked.path);
    if (copied == null) {
      importError = 'مش قادر أقرا الملف ده، جرّب ملف تاني.';
      notifyListeners();
      return false;
    }
    preferences = preferences.withRecording(copied);
    await preferencesStore.save(preferences);
    notifyListeners();
    await sync(city: city, configKey: configKey);
    return true;
  }

  // ---- the user's own adhan -------------------------------------------

  Future<bool> micAllowed() => recorder.micAllowed();

  /// Where a refused microphone is turned back on.
  Future<void> openAppSettings() => recorder.openAppSettings();

  Future<bool> requestMic() async {
    final allowed = await recorder.requestMic();
    notifyListeners();
    return allowed;
  }

  /// Starts recording. False means the microphone was refused.
  Future<bool> startRecording() async {
    final allowed = await recorder.requestMic();
    if (!allowed) {
      notifyListeners();
      return false;
    }
    final path = await recorder.start();
    recording = path != null;
    notifyListeners();
    return recording;
  }

  /// Stops, keeps the file, and makes it the sound. The file name is the
  /// recording's identity: a new recording is a new channel, which is the
  /// only way Android lets a channel's sound change.
  Future<AdhanSyncResult?> stopRecordingAndUse({
    required City city,
    required String configKey,
  }) async {
    final path = await recorder.stop();
    recording = false;
    if (path == null) {
      notifyListeners();
      return null;
    }
    preferences = preferences.withRecording(path);
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey);
  }

  Future<void> cancelRecording() async {
    final path = await recorder.stop();
    recording = false;
    if (path != null) await recorder.delete(path);
    notifyListeners();
  }

  Future<void> playRecording() async {
    final id = preferences.customRecordingId;
    if (id == null) return;
    previewing = true;
    notifyListeners();
    await recorder.play(id);
  }

  Future<void> stopPlayback() async {
    await recorder.stopPlayback();
    previewing = false;
    notifyListeners();
  }

  /// Forgets the recording: the sound goes back to the bundled chime and the
  /// file is deleted, so the app never points at a file that is not there.
  Future<AdhanSyncResult?> deleteRecording({
    required City city,
    required String configKey,
  }) async {
    final id = preferences.customRecordingId;
    if (id != null) await recorder.delete(id);
    preferences = preferences.withRecording(null);
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey);
  }
}
