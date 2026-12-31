import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_adhan/sakina_adhan.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

const cairo = City(
  id: 'cairo',
  nameAr: 'القاهرة',
  nameEn: 'Cairo',
  governorateAr: 'القاهرة',
  lat: 30.0444,
  lng: 31.2357,
  timezoneId: 'Africa/Cairo',
  source: 'test',
  reviewed: true,
);

void main() {
  group('what a file has to pass', () {
    test('a small mp3 is accepted', () {
      expect(adhanImportError(name: 'adhan.mp3', bytes: 900 * 1024), isNull);
    });

    test('a file that is not audio is refused with a reason', () {
      final error = adhanImportError(name: 'notes.pdf', bytes: 1000);
      expect(error, isNotNull);
      expect(error, contains('mp3'));
    });

    test('anything over 20 MB is refused, and says the size', () {
      final error = adhanImportError(
        name: 'huge.wav',
        bytes: adhanImportMaxBytes + 1,
      );
      expect(error, isNotNull);
      expect(error, contains('٢٠'));
    });

    test('an empty file is refused', () {
      expect(adhanImportError(name: 'empty.mp3', bytes: 0), isNotNull);
    });
  });

  group('recording and importing', () {
    late FakeAdhanRecorder recorder;
    late AdhanPreferencesStore preferencesStore;
    late AdhanController controller;

    setUp(() {
      recorder = FakeAdhanRecorder();
      final store = InMemoryKeyValueStore();
      preferencesStore = AdhanPreferencesStore(store: store);
      controller = AdhanController(
        preferencesStore: preferencesStore,
        scheduler: AdhanScheduler(
          gateway: RecordingGateway(),
          preferencesStore: preferencesStore,
          store: store,
          clock: () => DateTime(2026, 7, 1, 0, 1),
          offsetMinutesFor: (date, timezoneId) => 180,
        ),
        recorder: recorder,
      );
    });

    test('a recording becomes the sound, and the file is what names it',
        () async {
      await preferencesStore
          .save(const AdhanPreferences().withPrayer(Prayer.fajr, true));
      await controller.load();
      expect(await controller.startRecording(), isTrue);
      await controller.stopRecordingAndUse(
          city: cairo, configKey: 'egyptian_general_authority_of_survey');
      expect(controller.preferences.sound, AdhanSound.custom);
      expect(controller.preferences.customRecordingId, 'test/rec_1.m4a');
      expect(controller.preferences.effectiveSound, AdhanSound.custom);
    });

    test('a refused microphone records nothing and says so', () async {
      recorder.mic = false;
      recorder.grantOnRequest = false;
      await controller.load();
      expect(await controller.startRecording(), isFalse);
      expect(recorder.started, 0);
    });

    test('deleting the recording goes back to the chime and removes the file',
        () async {
      await preferencesStore
          .save(const AdhanPreferences().withRecording('test/rec_1.m4a'));
      await controller.load();
      await controller.deleteRecording(
          city: cairo, configKey: 'egyptian_general_authority_of_survey');
      expect(controller.preferences.sound, AdhanSound.chime);
      expect(controller.preferences.customRecordingId, isNull);
      expect(recorder.deleted, contains('test/rec_1.m4a'));
    });

    test('an oversized import is refused before anything is copied', () async {
      recorder.picked = const PickedAudio(
        name: 'big.wav',
        bytes: adhanImportMaxBytes + 10,
        path: '/tmp/big.wav',
      );
      await controller.load();
      expect(
          await controller.importAdhan(
              city: cairo, configKey: 'egyptian_general_authority_of_survey'),
          isFalse);
      expect(controller.importError, contains('٢٠'));
      expect(controller.preferences.customRecordingId, isNull);
    });

    test('a good import is copied into the app and becomes the sound',
        () async {
      recorder.picked = const PickedAudio(
        name: 'masjid.mp3',
        bytes: 400 * 1024,
        path: '/tmp/masjid.mp3',
      );
      recorder.copiedTo = 'files/adhan/import_1_masjid.mp3';
      await preferencesStore
          .save(const AdhanPreferences().withPrayer(Prayer.fajr, true));
      await controller.load();
      expect(
          await controller.importAdhan(
              city: cairo, configKey: 'egyptian_general_authority_of_survey'),
          isTrue);
      expect(controller.preferences.customRecordingId,
          'files/adhan/import_1_masjid.mp3');
      expect(controller.customSoundLabel, 'masjid.mp3');
    });

    test('the preview plays the full recording when one ships', () async {
      await controller.load();
      await controller.previewSound(AdhanSound.full);
      expect(recorder.playedRaw, 'adhan_full_preview');
      await controller.previewSound(AdhanSound.andrewler);
      expect(recorder.playedRaw, 'adhan_andrewler_28s');
    });
  });
}
