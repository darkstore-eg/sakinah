import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart' as adhkar;
import 'package:sakina_adhan/sakina_adhan.dart' as adhan;
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:sakina_update/sakina_update.dart';

import 'src/compass_source.dart';
import 'src/settings_store.dart';

/// Android/iOS (apps/mobile) entry point.
///
/// This file is the composition root: it wires concrete implementations
/// into domain interfaces and contains no feature logic. Prayer times
/// and qibla come from the prayer_wiring controller over
/// sakina_prayer_logic (computed on-device, no network); the update
/// checker is still a placeholder that reports "unknown".
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SakinaApp(
      updateChecker: const _PlaceholderUpdateChecker(),
      settingsStore: SharedPreferencesSettingsStore(),
      compassSource: SensorCompassSource(),
    ),
  );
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

class SakinaApp extends StatefulWidget {
  const SakinaApp({
    super.key,
    required this.updateChecker,
    required this.settingsStore,
    this.compassSource,
    this.now,
  });

  final UpdateChecker updateChecker;

  /// Where the city and clock settings live between launches.
  final SettingsStore settingsStore;

  /// Device compass. Null means this build has none (tests, and any
  /// platform where the sensor is not wired), and the qibla screen says
  /// so instead of showing a needle that never moves.
  final CompassSource? compassSource;

  /// Injectable clock for tests; defaults to the wall clock.
  final DateTime Function()? now;

  @override
  State<SakinaApp> createState() => _SakinaAppState();
}

class _SakinaAppState extends State<SakinaApp> {
  static const _noSensorAfter = Duration(seconds: 3);

  AppSettings? _settings;
  final _compass = QiblaCompass();
  StreamSubscription<CompassSample>? _samples;
  Timer? _noSensorTimer;

  /// Needed because the adhan screen is pushed from a callback that is
  /// built above the MaterialApp.
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// The adhkar section's text and today's counter. The repository reads
  /// the asset lazily, so nothing is parsed until the tab is opened.
  final _adhkarRepository = adhkar.AssetAdhkarRepository();
  final _adhkarProgress = adhkar.AdhkarProgressStore(
    store: adhkar.SharedPreferencesKeyValueStore(),
    clock: DateTime.now,
  );

  late final adhan.AdhanController _adhan = _buildAdhanController();

  adhan.AdhanController _buildAdhanController() {
    final store = adhan.SharedPreferencesKeyValueStore();
    final preferencesStore = adhan.AdhanPreferencesStore(store: store);
    return adhan.AdhanController(
      preferencesStore: preferencesStore,
      scheduler: adhan.AdhanScheduler(
        gateway: adhan.FlutterLocalNotificationsGateway(),
        preferencesStore: preferencesStore,
        store: store,
        clock: DateTime.now,
        offsetMinutesFor: adhan.tzUtcOffsetMinutes,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _startCompass();
  }

  Future<void> _loadSettings() async {
    final stored = await widget.settingsStore.load();
    if (!mounted) return;
    setState(() => _settings = stored ?? const AppSettings());
    // After the first frame, never during it: the adhan schedule is
    // rebuilt in the background so a slow notification plugin cannot
    // delay the app opening.
    unawaited(_startAdhan());
  }

  /// Loads the adhan switches and rebuilds the notification schedule if
  /// the day, the city, the calculation method or the switches changed.
  /// Every failure is swallowed: a notification problem must never stop
  /// the app from opening.
  Future<void> _startAdhan() async {
    try {
      await _adhan.load();
      if (!mounted) return;
      setState(() {});
      await _syncAdhan();
    } on Object {
      // Leave the switches off; the settings row stays honest.
    }
  }

  Future<void> _syncAdhan() async {
    final settings = _settings;
    if (settings == null || !_adhan.loaded) return;
    try {
      await _adhan.sync(
        city: cityForSettings(settings),
        configKey: settings.configKey,
      );
      if (!mounted) return;
      setState(() {});
    } on Object {
      // Same: the app keeps working without notifications.
    }
  }

  void _openAdhanSettings() {
    final settings = _settings;
    if (settings == null) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => adhan.AdhanSettingsScreen(
            controller: _adhan,
            city: cityForSettings(settings),
            configKey: settings.configKey,
          ),
        ),
      ),
    );
  }

  void _startCompass() {
    final source = widget.compassSource;
    if (source == null) {
      _compass.markUnavailable();
      return;
    }
    // A device with no magnetometer simply never emits: give it a few
    // seconds, then say the compass is unavailable rather than "loading"
    // forever.
    _noSensorTimer = Timer(_noSensorAfter, () {
      if (!mounted) return;
      if (_compass.status == CompassStatus.waiting) {
        setState(_compass.markUnavailable);
      }
    });
    _samples = source.samples.listen(
      (sample) {
        if (!mounted) return;
        setState(() => _compass.addSample(sample));
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(_compass.markUnavailable);
      },
    );
  }

  void _update(AppSettings settings) {
    setState(() => _settings = settings);
    unawaited(widget.settingsStore.save(settings));
    // A new city or calculation method means the adhan schedule is stale:
    // it is rebuilt here rather than trusted until the next launch.
    unawaited(_syncAdhan());
  }

  @override
  void dispose() {
    _noSensorTimer?.cancel();
    _samples?.cancel();
    widget.compassSource?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'سَكينة',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF1B5E4B)),
      ),
      home: settings == null
          ? const _LoadingScreen()
          : _PrayerShellHost(
              settings: settings,
              compassStatus: _compass.status,
              headingDegrees: _compass.headingDegrees,
              now: widget.now,
              onCitySelected: (id) => _update(settings.copyWith(cityId: id)),
              onClockFormatChanged: (use24Hour) =>
                  _update(settings.copyWith(use24Hour: use24Hour)),
              onDigitsChanged: (arabicDigits) =>
                  _update(settings.copyWith(arabicDigits: arabicDigits)),
              adhkarScreen: adhkar.AdhkarScreen(
                repository: _adhkarRepository,
                progressStore: _adhkarProgress,
                arabicDigits: settings.arabicDigits,
              ),
              adhanSummary: _adhan.preferences.summaryAr,
              onAdhanTap: _openAdhanSettings,
            ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(child: Text('سَكينة', style: SakinaType.display)),
    ),
  );
}

/// Holds the prayer controller and feeds its computed day into the
/// design-system shell: home gets the day's times in the chosen clock
/// format, qibla gets `qiblaBearingDegrees` plus the live heading.
class _PrayerShellHost extends StatefulWidget {
  const _PrayerShellHost({
    required this.settings,
    required this.compassStatus,
    required this.headingDegrees,
    this.now,
    this.onCitySelected,
    this.onClockFormatChanged,
    this.onDigitsChanged,
    this.adhkarScreen,
    this.adhanSummary,
    this.onAdhanTap,
  });

  final AppSettings settings;
  final CompassStatus compassStatus;
  final double? headingDegrees;
  final DateTime Function()? now;
  final void Function(String cityId)? onCitySelected;
  final void Function(bool use24Hour)? onClockFormatChanged;
  final void Function(bool arabicDigits)? onDigitsChanged;
  final Widget? adhkarScreen;
  final String? adhanSummary;
  final VoidCallback? onAdhanTap;

  @override
  State<_PrayerShellHost> createState() => _PrayerShellHostState();
}

class _PrayerShellHostState extends State<_PrayerShellHost> {
  final _controller = createPrayerScheduleController();

  @override
  Widget build(BuildContext context) {
    final city = cityForSettings(widget.settings);
    // One formatter for every number on the screen: the times and the Hijri
    // line read the same digit setting from here, never from the settings
    // record separately.
    final format = DisplayFormat.fromSettings(widget.settings);
    String clock(PrayerDay day, Prayer prayer) =>
        format.clock(day.minutes[prayer]!);
    final now = widget.now?.call() ?? DateTime.now();
    final inputs = tryPrayerInputsForCity(
      city: city,
      date: now,
      configKey: widget.settings.configKey,
    );
    if (inputs == null) {
      // No tz mechanism for this zone in this tree. Say so; never let it
      // throw out of build and never show Cairo's times for another city.
      return _UnsupportedTimezone(city: city);
    }
    final day = _controller.refresh(inputs);
    final next = day.nextPrayer(now.hour * 60 + now.minute);
    final String nextPrayer;
    final String nextPrayerTime;
    if (next != null) {
      nextPrayer = prayerNameAr(next);
      nextPrayerTime = clock(day, next);
    } else {
      // After Isha the next prayer is tomorrow's Fajr.
      final tomorrowInputs = tryPrayerInputsForCity(
        city: city,
        date: DateTime(now.year, now.month, now.day + 1),
        configKey: widget.settings.configKey,
      );
      if (tomorrowInputs == null) {
        return _UnsupportedTimezone(city: city);
      }
      final tomorrow = _controller.refresh(tomorrowInputs);
      nextPrayer = '${prayerNameAr(Prayer.fajr)} (غدًا)';
      nextPrayerTime = clock(tomorrow, Prayer.fajr);
    }
    return SakinaShell(
      prayers: [
        for (final p in Prayer.values)
          PrayerEntry(prayerNameAr(p), clock(day, p), isNext: p == next),
      ],
      nextPrayer: nextPrayer,
      nextPrayerTime: nextPrayerTime,
      cityName: city.nameAr,
      hijriLabel: format.hijri(HijriDate.fromGregorian(now)),
      qiblaBearingDegrees: qiblaBearingDegrees(city.lat, city.lng),
      clockUse24Hour: widget.settings.use24Hour,
      arabicDigits: widget.settings.arabicDigits,
      compassStatus: widget.compassStatus,
      headingDegrees: widget.headingDegrees,
      cities: [
        for (final c in egyptCities)
          CityOption(
            id: c.id,
            nameAr: c.nameAr,
            governorateAr: c.governorateAr,
          ),
      ],
      selectedCityId: city.id,
      onCitySelected: widget.onCitySelected,
      onClockFormatChanged: widget.onClockFormatChanged,
      onDigitsChanged: widget.onDigitsChanged,
      adhkarScreen: widget.adhkarScreen,
      adhanSummary: widget.adhanSummary,
      onAdhanTap: widget.onAdhanTap,
    );
  }
}

/// Honest dead end for a city whose timezone this build cannot resolve.
class _UnsupportedTimezone extends StatelessWidget {
  const _UnsupportedTimezone({required this.city});
  final City city;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SakinaSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('سَكينة', style: SakinaType.display),
              const SizedBox(height: SakinaSpacing.lg),
              Text(
                'مواقيت ${city.nameAr} مش متاحة في النسخة دي: '
                'المنطقة الزمنية ${city.timezoneId} محتاجة قاعدة بيانات '
                'توقيت مش موجودة في التطبيق لسه. مش بنعرض مواقيت مدينة '
                'تانية بدالها.',
                style: SakinaType.body,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
