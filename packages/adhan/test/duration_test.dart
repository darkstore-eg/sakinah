import 'dart:typed_data';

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

/// Two kilobytes of made-up audio: enough to stand in for a recording
/// without carrying one into the test.
final payload = Uint8List.fromList(List<int>.generate(2048, (i) => i % 251));

void main() {
  late RecordingGateway gateway;
  late InMemoryKeyValueStore store;
  late AdhanPreferencesStore preferencesStore;
  late FakeAdhanDownloader downloader;
  late List<String> savedIds;

  final manifest = <String, AdhanFullAudio>{
    'full': AdhanFullAudio(
      id: 'aqib',
      bytes: payload.length,
      sha256: sha256Hex(payload),
    ),
  };

  AdhanController buildController() => AdhanController(
        preferencesStore: preferencesStore,
        scheduler: AdhanScheduler(
          gateway: gateway,
          preferencesStore: preferencesStore,
          store: store,
          clock: () => DateTime(2026, 7, 1, 0, 1),
          offsetMinutesFor: (date, timezoneId) => 180,
        ),
        downloader: downloader,
        fullAudios: manifest,
        saveFullAudio: (id, bytes) async {
          savedIds.add(id);
          return '/data/user/0/app/files/adhan/full_$id.mp3';
        },
      );

  setUp(() {
    gateway = RecordingGateway();
    store = InMemoryKeyValueStore();
    preferencesStore = AdhanPreferencesStore(store: store);
    downloader = FakeAdhanDownloader();
    savedIds = <String>[];
  });

  /// Fajr on, with the Aaqib recording chosen: the one recitation the test
  /// manifest gives a full file.
  Future<void> enableFajr(AdhanPreferences preferences) =>
      preferencesStore.save(
        preferences.withPrayer(Prayer.fajr, true).withSound(AdhanSound.full),
      );

  test('the alert is scheduled with the duration the user picked', () async {
    await enableFajr(const AdhanPreferences().withDuration(AdhanDuration.ten));
    await buildController()
        .sync(city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(gateway.lastDuration, AdhanDuration.ten);
  });

  test('a full recording plays through the same content URI a recording uses',
      () async {
    await enableFajr(const AdhanPreferences().withDuration(AdhanDuration.full));
    final controller = buildController();
    await controller.fullAudioStore.save(
      'full',
      '/data/user/0/app/files/adhan/full_aqib.mp3',
    );
    await controller.load();
    await controller.sync(
        city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(
      gateway.lastCustomUri,
      'content://com.sakina.sakina_mobile.fileprovider/adhan/full_aqib.mp3',
    );
  });

  test('a full duration with nothing downloaded keeps the bundled cut',
      () async {
    await enableFajr(const AdhanPreferences().withDuration(AdhanDuration.full));
    await buildController()
        .sync(city: cairo, configKey: 'egyptian_general_authority_of_survey');
    // No local file: the channel falls back to the sound it ships with
    // rather than asking Android to play something that is not there.
    expect(gateway.lastCustomUri, isNull);
  });

  test('a download that does not match its hash is refused', () async {
    await enableFajr(const AdhanPreferences());
    downloader.bytes = Uint8List.fromList(List<int>.filled(2048, 7));
    final controller = buildController();
    await controller.load();
    final ok = await controller.ensureFull('full');
    expect(ok, isFalse);
    expect(savedIds, isEmpty);
    expect(controller.downloadError, isNotNull);
    expect(controller.downloadProgress, isNull);
  });

  test('a refused download leaves the alert on the cut, never silent',
      () async {
    await enableFajr(const AdhanPreferences());
    downloader.bytes = Uint8List.fromList(List<int>.filled(10, 1));
    final controller = buildController();
    await controller.load();
    await controller.setDuration(
      AdhanDuration.full,
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
    );
    expect(controller.preferences.duration, AdhanDuration.cut);
    expect(gateway.lastDuration, AdhanDuration.cut);
    expect(gateway.lastCustomUri, isNull);
  });

  test('a good download is saved once and then reused', () async {
    await enableFajr(const AdhanPreferences());
    downloader.bytes = payload;
    final controller = buildController();
    await controller.load();
    await controller.setDuration(
      AdhanDuration.full,
      city: cairo,
      configKey: 'egyptian_general_authority_of_survey',
    );
    expect(controller.preferences.duration, AdhanDuration.full);
    expect(controller.downloadError, isNull);
    expect(savedIds, ['aqib']);
    expect(
      controller.fullAudioPath('full'),
      '/data/user/0/app/files/adhan/full_aqib.mp3',
    );
    expect(gateway.lastCustomUri, endsWith('full_aqib.mp3'));

    // Already on the device: no second request.
    expect(await controller.ensureFull('full'), isTrue);
    expect(downloader.calls, 1);
  });

  test('the download asks the host for the recitation it was chosen for',
      () async {
    await enableFajr(const AdhanPreferences());
    downloader.bytes = payload;
    final controller = buildController();
    await controller.load();
    await controller.ensureFull('full');
    expect(downloader.lastUrl, 'https://bixel-studio.pages.dev/adhan/aqib.mp3');
  });

  test('a recitation with no hosted full recording cannot download', () async {
    await enableFajr(const AdhanPreferences());
    final controller = buildController();
    await controller.load();
    expect(controller.hasFullRecording(AdhanSound.chime), isFalse);
    expect(await controller.ensureFull('chime'), isFalse);
    expect(downloader.calls, 0);
  });
}
