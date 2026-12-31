/// Holds the adhan switches and drives the schedule.
///
/// The UI listens to this; the app composition root owns one instance. A
/// toggle saves first (so the choice survives a restart even if the OS
/// refuses notifications), then syncs.
library;

import 'package:flutter/foundation.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'importer.dart';
import 'preferences.dart';
import 'recorder.dart';
import 'scheduler.dart';

final class AdhanController extends ChangeNotifier {
  AdhanController({
    required this.preferencesStore,
    required this.scheduler,
    AdhanRecorder? recorder,
  }) : recorder = recorder ?? PlatformAdhanRecorder();

  final AdhanPreferencesStore preferencesStore;
  final AdhanScheduler scheduler;
  final AdhanRecorder recorder;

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
  bool loaded = false;
  bool busy = false;

  Future<void> load() async {
    preferences = await preferencesStore.load();
    loaded = true;
    notifyListeners();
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
      );
      lastResult = result;
      return result;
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
    await preferencesStore.save(preferences);
    notifyListeners();
    return sync(city: city, configKey: configKey);
  }

  /// Posts one notification now, with the saved sound.
  Future<void> testNotification() => scheduler.testNotification();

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
