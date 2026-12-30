import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:test/test.dart';

void main() {
  PrayerInputs base({
    DateTime? date,
    String timezoneId = 'Africa/Cairo',
    int utcOffsetMinutes = 120,
    double lat = 30.0444,
    double lng = 31.2357,
    String cityId = 'cairo',
    String configKey = 'egyptian_general_authority_of_survey',
  }) => PrayerInputs(
    date: date ?? DateTime(2026, 12, 30),
    timezoneId: timezoneId,
    utcOffsetMinutes: utcOffsetMinutes,
    lat: lat,
    lng: lng,
    cityId: cityId,
    configKey: configKey,
  );

  group('recompute-on-change (#961)', () {
    test('same inputs do not recompute; time-of-day is ignored', () {
      var calls = 0;
      final c = PrayerScheduleController<String>(
        calculate: (i) => 'day-${++calls}',
      );
      expect(c.refresh(base()), 'day-1');
      expect(c.refresh(base(date: DateTime(2026, 12, 30, 23, 59))), 'day-1');
      expect(c.computeCount, 1);
    });

    test('day change recomputes', () {
      final c = PrayerScheduleController<String>(
        calculate: (i) => '${i.date.day}',
      );
      expect(c.refresh(base()), '30');
      expect(c.refresh(base(date: DateTime(2026, 12, 31))), '31');
      expect(c.computeCount, 2);
    });

    test('timezone change recomputes even at the same offset', () {
      final c = PrayerScheduleController<String>(
        calculate: (i) => i.timezoneId,
      );
      c.refresh(base());
      expect(c.refresh(base(timezoneId: 'Africa/Khartoum')), 'Africa/Khartoum');
      expect(c.computeCount, 2);
    });

    test('DST offset change recomputes (Egypt winter +2 -> summer +3)', () {
      final c = PrayerScheduleController<int>(
        calculate: (i) => i.utcOffsetMinutes,
      );
      expect(c.refresh(base()), 120);
      expect(
        c.refresh(base(date: DateTime(2026, 7, 15), utcOffsetMinutes: 180)),
        180,
      );
      expect(c.computeCount, 2);
    });

    test('location or city change recomputes', () {
      final c = PrayerScheduleController<String>(calculate: (i) => i.cityId);
      c.refresh(base());
      expect(
        c.refresh(base(lat: 31.2001, lng: 29.9187, cityId: 'alexandria')),
        'alexandria',
      );
      expect(c.computeCount, 2);
    });

    test('config change recomputes; invalidate forces recompute', () {
      var calls = 0;
      final c = PrayerScheduleController<int>(calculate: (i) => ++calls);
      c.refresh(base());
      c.refresh(base(configKey: 'muslim_world_league'));
      expect(c.computeCount, 2);
      c.invalidate();
      c.refresh(base(configKey: 'muslim_world_league'));
      expect(c.computeCount, 3);
    });
  });

  group('concrete composition (configKey map + offset from timezoneId)', () {
    const cairo = City(
      id: 'cairo',
      nameAr: 'القاهرة',
      nameEn: 'Cairo',
      governorateAr: 'القاهرة',
      lat: 30.0444,
      lng: 31.2357,
      timezoneId: 'Africa/Cairo',
      source: 'verified reference coordinates',
      reviewed: true,
    );

    test('Africa/Cairo offset comes from egyptUtcOffsetMinutes (DST)', () {
      expect(utcOffsetMinutesForCity(cairo, DateTime(2026, 12, 30)), 120);
      expect(utcOffsetMinutesForCity(cairo, DateTime(2026, 7, 1)), 180);
      expect(
        prayerInputsForCity(
          city: cairo,
          date: DateTime(2026, 7, 1),
        ).utcOffsetMinutes,
        180,
      );
    });

    test('non-Cairo zone: caller-resolved offset used, else throws', () {
      const makkah = City(
        id: 'makkah',
        nameAr: 'مكة المكرمة',
        nameEn: 'Makkah',
        governorateAr: 'مكة المكرمة',
        lat: 21.4225,
        lng: 39.8262,
        timezoneId: 'Asia/Riyadh',
        source: 'test fixture',
        reviewed: true,
      );
      expect(
        utcOffsetMinutesForCity(
          makkah,
          DateTime(2026, 7, 1),
          callerResolvedOffsetMinutes: 180,
        ),
        180,
      );
      expect(
        () => utcOffsetMinutesForCity(makkah, DateTime(2026, 7, 1)),
        throwsUnsupportedError,
      );
    });

    test('changing configKey changes Fajr through the controller', () {
      final controller = createPrayerScheduleController();
      final date = DateTime(2026, 7, 1);
      final egyptian = controller.refresh(
        prayerInputsForCity(city: cairo, date: date),
      );
      final mwl = controller.refresh(
        prayerInputsForCity(
          city: cairo,
          date: date,
          configKey: 'muslim_world_league',
        ),
      );
      // Cairo 2026-07-01 (UTC+3): Egyptian 19.5° vs MWL 18°.
      expect(egyptian.format(Prayer.fajr), '04:12');
      expect(mwl.format(Prayer.fajr), '04:21');
      expect(controller.computeCount, 2);
    });

    test('unknown configKey throws instead of defaulting', () {
      expect(() => prayerConfigForKey('nope'), throwsArgumentError);
      expect(
        prayerConfigForKey('umm_al_qura_ramadan').ishaMinutesAfterMaghrib,
        120,
      );
    });
  });
}
