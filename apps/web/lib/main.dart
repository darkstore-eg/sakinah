import 'package:material_ui/material_ui.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_heart/sakina_heart.dart' as heart;
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

/// Web/PWA (apps/web) entry point.
///
/// This file is the composition root: it wires concrete implementations
/// into domain interfaces and contains no feature logic. Prayer times
/// and qibla come from the prayer_wiring controller over
/// sakina_prayer_logic (computed on-device, no network); the update
/// checker is still a placeholder that reports "unknown".
void main() {
  runApp(const SakinaApp(updateChecker: _PlaceholderUpdateChecker()));
}

final class _PlaceholderUpdateChecker implements UpdateChecker {
  const _PlaceholderUpdateChecker();

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

/// Default city until a reviewed city data pack / location picker
/// ships: Cairo, with the coordinates verified in prayer_logic's
/// reference table. `Africa/Cairo` resolves its UTC offset (DST
/// included) via `egyptUtcOffsetMinutes` in prayer_wiring.
const defaultCity = City(
  id: 'cairo',
  nameAr: 'القاهرة',
  nameEn: 'Cairo',
  governorateAr: 'القاهرة',
  lat: 30.0444,
  lng: 31.2357,
  timezoneId: 'Africa/Cairo',
  source: 'prayer_logic verified reference coordinates',
  reviewed: true,
);

class SakinaApp extends StatelessWidget {
  const SakinaApp({
    super.key,
    required this.updateChecker,
    this.city = defaultCity,
    this.configKey = 'egyptian_general_authority_of_survey',
    this.now,
  });

  final UpdateChecker updateChecker;
  final City city;

  /// Calculation method key, mapped to a `PrayerConfig` by
  /// prayer_wiring's `prayerConfigForKey`.
  final String configKey;

  /// Injectable clock for tests; defaults to the wall clock.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppNameAr,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF1B5E4B)),
      ),
      home: _PrayerShellHost(city: city, configKey: configKey, now: now),
    );
  }
}

/// Holds the prayer controller and feeds its computed day into the
/// design-system shell: home gets `prayers` + `nextPrayer`, qibla gets
/// `qiblaBearingDegrees` for the current city. The other screens keep
/// their badged sample data for now.
class _PrayerShellHost extends StatefulWidget {
  const _PrayerShellHost({
    required this.city,
    required this.configKey,
    this.now,
  });

  final City city;
  final String configKey;
  final DateTime Function()? now;

  @override
  State<_PrayerShellHost> createState() => _PrayerShellHostState();
}

class _PrayerShellHostState extends State<_PrayerShellHost> {
  final _controller = createPrayerScheduleController();

  /// مرآة القلب وبوصلة الخير. Both records live in this browser's own
  /// storage: no account, no server, and nothing sent anywhere.
  late final heart.MirrorStore _mirrorStore = heart.MirrorStore(
    store: heart.SharedPreferencesKeyValueStore(),
    clock: _heartClock,
  );
  late final heart.CompassStore _compassStore = heart.CompassStore(
    store: heart.SharedPreferencesKeyValueStore(),
    clock: _heartClock,
  );

  /// The clock the heart records count days by.
  DateTime _heartClock() => widget.now?.call() ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final now = widget.now?.call() ?? DateTime.now();
    final day = _controller.refresh(
      prayerInputsForCity(
        city: widget.city,
        date: now,
        configKey: widget.configKey,
      ),
    );
    final next = day.nextPrayer(now.hour * 60 + now.minute);
    final String nextPrayer;
    final String nextPrayerTime;
    if (next != null) {
      nextPrayer = prayerNameAr(next);
      nextPrayerTime = day.format(next);
    } else {
      // After Isha the next prayer is tomorrow's Fajr.
      final tomorrow = _controller.refresh(
        prayerInputsForCity(
          city: widget.city,
          date: DateTime(now.year, now.month, now.day + 1),
          configKey: widget.configKey,
        ),
      );
      nextPrayer = '${prayerNameAr(Prayer.fajr)} (غدًا)';
      nextPrayerTime = tomorrow.format(Prayer.fajr);
    }
    return SakinaShell(
      prayers: [
        for (final p in Prayer.values)
          PrayerEntry(prayerNameAr(p), day.format(p), isNext: p == next),
      ],
      nextPrayer: nextPrayer,
      nextPrayerTime: nextPrayerTime,
      cityName: widget.city.nameAr,
      hijriLabel: HijriDate.fromGregorian(now).toString(),
      qiblaBearingDegrees: qiblaBearingDegrees(
        widget.city.lat,
        widget.city.lng,
      ),
      heartScreen: heart.HeartDailyScreen(
        mirrorStore: _mirrorStore,
        compassStore: _compassStore,
      ),
    );
  }
}
