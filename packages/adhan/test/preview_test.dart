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
  late RecordingGateway gateway;
  late FakeAdhanRecorder recorder;
  late InMemoryKeyValueStore store;
  late AdhanPreferencesStore preferencesStore;

  AdhanController buildController() => AdhanController(
        preferencesStore: preferencesStore,
        scheduler: AdhanScheduler(
          gateway: gateway,
          preferencesStore: preferencesStore,
          store: store,
          clock: () => DateTime(2026, 7, 1, 0, 1),
          offsetMinutesFor: (date, timezoneId) => 180,
        ),
        recorder: recorder,
        saveFullAudio: (id, bytes) async => '/tmp/full_$id.mp3',
      );

  setUp(() {
    gateway = RecordingGateway();
    recorder = FakeAdhanRecorder();
    store = InMemoryKeyValueStore();
    preferencesStore = AdhanPreferencesStore(store: store);
  });

  test('a second preview stops the first before it starts', () async {
    final controller = buildController();
    await controller.load();
    await controller.previewSound(AdhanSound.full);
    expect(recorder.playedRaw, 'adhan_full_preview');
    expect(recorder.stops, 1);

    await controller.previewSound(AdhanSound.andrewler);
    // One more stop, then the new sound: the first never keeps playing
    // under the second.
    expect(recorder.stops, 2);
    expect(recorder.playedRaw, 'adhan_andrewler_28s');
    expect(controller.previewing, isTrue);
  });

  test('leaving the screen stops the preview', () async {
    final controller = buildController();
    await controller.load();
    await controller.previewSound(AdhanSound.full);
    await controller.stopPreview();
    expect(controller.previewing, isFalse);
    expect(recorder.stops, 2);
  });

  test('a test notification stops the in-app preview first', () async {
    final controller = buildController();
    await controller.load();
    await controller.previewSound(AdhanSound.full);
    await controller.testNotification();
    expect(controller.previewing, isFalse);
    expect(recorder.stops, 2);
    expect(gateway.tests, 1);
  });

  test('the duration and the sound both reach the alert', () async {
    await preferencesStore.save(
      const AdhanPreferences()
          .withPrayer(Prayer.fajr, true)
          .withSound(AdhanSound.rifat)
          .withDuration(AdhanDuration.ten),
    );
    await buildController()
        .sync(city: cairo, configKey: 'egyptian_general_authority_of_survey');
    expect(gateway.lastSound, AdhanSound.rifat);
    expect(gateway.lastDuration, AdhanDuration.ten);
  });
}
