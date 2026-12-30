import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:test/test.dart';

void main() {
  final cairo = cityById('cairo')!;

  City cityIn(String timezoneId) => City(
    id: 'elsewhere',
    nameAr: 'مدينة',
    nameEn: 'Elsewhere',
    governorateAr: 'محافظة',
    lat: 24.7,
    lng: 46.7,
    timezoneId: timezoneId,
    source: 'test',
    reviewed: true,
  );

  const noonInCairo = AppSettings(adhanPrayers: {Prayer.fajr, Prayer.dhuhr});

  group('buildAdhanPlan', () {
    test('no prayer switched on means nothing is scheduled', () {
      final plan = buildAdhanPlan(
        settings: const AppSettings(),
        city: cairo,
        from: DateTime(2026, 12, 30, 0, 1),
      );
      expect(plan, isEmpty);
    });

    test('schedules one alert per chosen prayer per day, in order', () {
      final plan = buildAdhanPlan(
        settings: noonInCairo,
        city: cairo,
        from: DateTime(2026, 12, 30, 0, 1),
      );
      expect(plan, hasLength(kAdhanPlanDays * 2));
      expect(plan.every((a) => a.prayer != Prayer.sunrise), isTrue);
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].at.isAfter(plan[i - 1].at), isTrue);
      }
      expect(plan.map((a) => a.id).toSet(), hasLength(plan.length));
    });

    test('alerts already in the past are skipped, not scheduled', () {
      final plan = buildAdhanPlan(
        settings: noonInCairo,
        city: cairo,
        // After both today's Fajr and today's Dhuhr.
        from: DateTime(2026, 12, 30, 23, 30),
      );
      expect(plan, hasLength((kAdhanPlanDays - 1) * 2));
      expect(
        plan.every((a) => a.at.isAfter(DateTime(2026, 12, 30, 23, 30))),
        isTrue,
      );
    });

    test('the alert instant is the city clock, DST included', () {
      // 2026-12-30 is winter time in Egypt: UTC+2, Fajr 05:18 local.
      final plan = buildAdhanPlan(
        settings: const AppSettings(adhanPrayers: {Prayer.fajr}),
        city: cairo,
        from: DateTime.utc(2026, 12, 29, 12),
        days: 2,
      );
      final first = plan.first;
      expect(first.at.isUtc, isTrue);
      expect(first.at.hour, 3); // 05:18 Cairo = 03:18 UTC
      expect(first.at.minute, 18);
      expect(first.at.day, 30);
    });

    test('summer time is applied to the same city', () {
      final plan = buildAdhanPlan(
        settings: const AppSettings(adhanPrayers: {Prayer.fajr}),
        city: cairo,
        from: DateTime.utc(2026, 7, 14),
        days: 1,
      );
      // July is UTC+3, so a ~04:2x local Fajr lands around 01:2x UTC.
      expect(plan, hasLength(1));
      expect(plan.first.at.hour, 1);
      expect(plan.first.at.day, 14);
    });

    test('Hanafi Asr is later than the majority Asr', () {
      final majority = buildAdhanPlan(
        settings: const AppSettings(adhanPrayers: {Prayer.asr}),
        city: cairo,
        from: DateTime(2026, 12, 30, 0, 1),
        days: 1,
      );
      final hanafi = buildAdhanPlan(
        settings: const AppSettings(
          adhanPrayers: {Prayer.asr},
          madhab: AsrMadhab.hanafi,
        ),
        city: cairo,
        from: DateTime(2026, 12, 30, 0, 1),
        days: 1,
      );
      expect(hanafi.first.at.isAfter(majority.first.at), isTrue);
    });

    test('the alert carries the prayer, the city and the digit setting', () {
      final plan = buildAdhanPlan(
        settings: const AppSettings(adhanPrayers: {Prayer.maghrib}),
        city: cairo,
        from: DateTime(2026, 12, 30, 0, 1),
        days: 1,
      );
      expect(plan.first.titleAr, contains('المغرب'));
      expect(plan.first.bodyAr, contains('القاهرة'));
      expect(RegExp('[0-9]').hasMatch(plan.first.bodyAr), isFalse);
      expect(plan.first.alert, AdhanAlert.soundAndVibration);
    });

    test('a zone this build cannot resolve schedules nothing', () {
      final plan = buildAdhanPlan(
        settings: noonInCairo,
        city: cityIn('Asia/Tokyo'),
        from: DateTime(2026, 12, 30, 0, 1),
      );
      expect(plan, isEmpty);
    });

    test('the same inputs give the same ids (replace, never duplicate)', () {
      final a = buildAdhanPlan(
        settings: noonInCairo,
        city: cairo,
        from: DateTime(2026, 12, 30, 1),
      );
      final b = buildAdhanPlan(
        settings: noonInCairo,
        city: cairo,
        from: DateTime(2026, 12, 30, 2),
      );
      expect(a.map((e) => e.id), b.map((e) => e.id));
    });
  });
}
