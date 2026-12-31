import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart' as adhkar;
import 'package:path_provider/path_provider.dart';
import 'package:sakina_adhan/sakina_adhan.dart' as adhan;
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_hadith/sakina_hadith.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:sakina_quran/quran.dart' show Ayah, SavedAyahStore;
import 'package:sakina_update/sakina_update.dart';

import 'src/answer_config.dart';
import 'src/app_version.dart';
import 'src/books_index.dart';
import 'src/books_service.dart';
import 'src/compass_source.dart';
import 'src/hadith_actions.dart';
import 'src/hadith_saved_store.dart';
import 'src/last_position_store.dart';
import 'src/packs_host.dart';
import 'src/quran_host.dart';
import 'src/quran_saved_store.dart';
import 'src/settings_store.dart';
import 'src/settings_view.dart';
import 'src/support_actions.dart';
import 'src/update_notice_store.dart';
import 'src/update_source.dart';
import 'src/url_opener.dart';

/// Android/iOS (apps/mobile) entry point.
///
/// This file is the composition root: it wires concrete implementations
/// into domain interfaces and contains no feature logic. Prayer times and
/// qibla come from the prayer_wiring controller over sakina_prayer_logic
/// (computed on-device, no network).
///
/// The update check reads one static JSON manifest over HTTPS and can never
/// hold the app up: offline, a timeout, or anything unreadable simply means
/// "no update known".
/// Reads one bundled hadith asset, or nothing when the build has no dataset.
Future<String?> _loadHadithAsset(String path) async {
  try {
    return await rootBundle
        .loadString(path)
        .timeout(const Duration(seconds: 5));
  } on Object {
    return null;
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SakinaApp(
      updateChecker: ManifestUpdateChecker(
        manifestUrl: Uri.parse(updateManifestUrl),
        fetch: HttpManifestFetcher().call,
      ),
      settingsStore: SharedPreferencesSettingsStore(),
      compassSource: SensorCompassSource(),
      updateNoticeStore: SharedPreferencesUpdateNoticeStore(),
      urlOpener: const PlatformUrlOpener().call,
      lastPositionStore: const SharedPreferencesLastPositionStore(),
      savedAyahStore: const SharedPreferencesSavedAyahStore(),
    ),
  );
}

class SakinaApp extends StatefulWidget {
  const SakinaApp({
    super.key,
    required this.updateChecker,
    required this.settingsStore,
    this.compassSource,
    this.updateNoticeStore,
    this.urlOpener,
    this.versionName = appVersionName,
    this.versionCode = appVersionCode,
    this.supportActions = const SupportActions(),
    this.now,
    this.hadithLibrary,
    this.showDebugBanner = true,
    this.lastPositionStore,
    this.savedAyahStore,
  });

  final UpdateChecker updateChecker;

  /// Remembers a dismissed update so the same version is not offered again
  /// on the next launch. Null remembers nothing (tests).
  final UpdateNoticeStore? updateNoticeStore;

  /// Opens the APK download link. Null means this build cannot open one.
  final UrlOpener? urlOpener;

  /// The version this build reports to the update check. It is also what
  /// the settings screen shows: one source, not a second constant.
  final String versionName;
  final int versionCode;

  /// The mail composer, the share sheet and the store listing behind the
  /// support section. Faked in tests so a tap never leaves the test.
  final SupportActions supportActions;

  /// Where the city and clock settings live between launches.
  final SettingsStore settingsStore;

  /// Device compass. Null means this build has none (tests, and any
  /// platform where the sensor is not wired), and the qibla screen says
  /// so instead of showing a needle that never moves.
  final CompassSource? compassSource;

  /// Injectable clock for tests; defaults to the wall clock.
  final DateTime Function()? now;

  /// The hadith library. Defaults to the bundled one; tests pass their own.
  final BundledHadithLibrary? hadithLibrary;

  /// The red DEBUG ribbon. The shipped app never shows it (release builds
  /// drop it anyway); the store screenshot entry point turns it off so the
  /// captures do not carry it.
  final bool showDebugBanner;

  /// Where the section and the mushaf page the reader stopped on are kept
  /// between launches. Null remembers nothing (tests, and a build with no
  /// storage), and the app then opens on home every time.
  final LastPositionStore? lastPositionStore;

  /// Where the saved ayat live. Null leaves the reader without a save
  /// button rather than one that forgets.
  final SavedAyahStore? savedAyahStore;

  @override
  State<SakinaApp> createState() => _SakinaAppState();
}

/// Shortest angular distance between two headings, 0..180.
double _angleBetween(double a, double b) {
  final delta = (a - b) % 360;
  final wrapped = delta > 180 ? delta - 360 : delta;
  return wrapped.abs();
}

class _SakinaAppState extends State<SakinaApp> {
  static const _noSensorAfter = Duration(seconds: 3);

  AppSettings? _settings;

  /// Where the app was last time. Starts at home and no page: a first run
  /// has no history, and the screen that asks for it says so.
  LastPosition _position = const LastPosition();

  /// A newer build the manifest named and the person has not answered yet.
  UpdateInfo? _pendingUpdate;

  final _compass = QiblaCompass();

  /// When the first sample arrived: the compass smooths by real time, so
  /// every sample is stamped from here rather than counted.
  final _clock = Stopwatch()..start();
  StreamSubscription<CompassSample>? _samples;
  Timer? _noSensorTimer;

  /// What the screen was last built with. A sample that would not move the
  /// needle is dropped instead of rebuilding the whole app for it.
  double? _paintedHeading;
  CompassStatus? _paintedStatus;

  /// Smallest change worth a rebuild. The compass' own deadband is the same
  /// order of magnitude; this only stops a rebuild when the heading moved
  /// but the screen cannot show it.
  static const _repaintDegrees = 0.3;

  /// The adhkar section's text and today's counter. The corpus is read
  /// lazily, the first time the tab is opened, so app start never touches
  /// the 184 KB asset.
  final _adhkarRepository = adhkar.AssetAdhkarRepository();
  final _adhkarProgress = adhkar.AdhkarProgressStore(
    store: adhkar.SharedPreferencesKeyValueStore(),
    clock: DateTime.now,
  );

  /// The content packs and the tafsir. Null until the directories are
  /// ready, and null for good when the device gives the app no writable
  /// directory: the app then has no library and no tafsir, and says so,
  /// instead of a section that fails on the first tap.
  PacksHost? _packs;

  /// The adhan switches and the schedule behind them. One controller for
  /// the whole app: the settings rows read it and write through it.
  late final adhan.AdhanController _adhan = _createAdhanController();

  adhan.AdhanController _createAdhanController() {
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
      saveFullAudio: _saveFullAdhan,
    );
  }

  /// Writes a downloaded full recording into the app's own files, in the
  /// one directory the FileProvider shares with the notification system:
  /// `filesDir/adhan`. The channel plays it through a content URI exactly
  /// like a recording the user made.
  Future<String?> _saveFullAdhan(String id, Uint8List bytes) async {
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/adhan');
      await dir.create(recursive: true);
      final file = File('${dir.path}/full_$id.mp3');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _startCompass();
    // Never awaited by the UI: the app is usable before, during and after.
    unawaited(_checkForUpdate());
  }

  Future<void> _loadSettings() async {
    final stored = await widget.settingsStore.load();
    final position = await widget.lastPositionStore?.load();
    if (!mounted) return;
    if (position != null) _position = position;
    _applyDeclination(stored ?? const AppSettings());
    setState(() => _settings = stored ?? const AppSettings());
    // After the first frame, never during it: the adhan schedule is rebuilt
    // in the background so a slow notification plugin cannot delay the app
    // opening.
    unawaited(_startAdhan());
    unawaited(_openPacks());
  }

  /// Opens the library: the pack directories, the bundled tafsir, and the
  /// catalog. Never blocks the app: the prayer screen is already up, and a
  /// slow network only delays the catalog.
  Future<void> _openPacks() async {
    final host = await PacksHost.open();
    if (!mounted) {
      host?.dispose();
      return;
    }
    setState(() => _packs = host);
  }

  /// Loads the adhan switches and rebuilds the schedule if the day, the
  /// city, the calculation method or the switches changed. Every failure is
  /// swallowed: a notification problem must never stop the app opening.
  Future<void> _startAdhan() async {
    try {
      await _adhan.load();
      if (!mounted) return;
      setState(() {});
      await _syncAdhan();
    } on Object {
      // The switches stay off and the settings note says nothing.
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

  /// The qibla bearing is measured from true north, the magnetometer reads
  /// magnetic north, and the gap between them depends on where the person is
  /// and on the date. The World Magnetic Model is computed on the device, so
  /// the needle points at the qibla rather than a few degrees off it.
  void _applyDeclination(AppSettings settings) {
    final city = cityForSettings(settings);
    _compass.declinationDegrees = magneticDeclinationDegrees(
      latitudeDegrees: city.lat,
      longitudeDegrees: city.lng,
      decimalYear: decimalYearOf(DateTime.now()),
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
        _compass.markUnavailable();
        _repaintIfMoved();
      }
    });
    _samples = source.samples.listen(
      (sample) {
        if (!mounted) return;
        _compass.addSample(sample, at: _clock.elapsed);
        _repaintIfMoved();
      },
      onError: (Object _) {
        if (!mounted) return;
        _compass.markUnavailable();
        _repaintIfMoved();
      },
    );
  }

  /// Rebuilds the app only when the compass has something new to show.
  ///
  /// A magnetometer sample arrives several times a second, and every one of
  /// them used to rebuild the whole shell: the prayer times, the Hijri date
  /// and the city lookup all over again. That work is what makes a needle
  /// stutter, so a sample that does not move the needle by a visible amount
  /// never reaches the widget tree.
  void _repaintIfMoved() {
    final heading = _compass.headingDegrees;
    final status = _compass.status;
    final moved =
        heading == null ||
        _paintedHeading == null ||
        _angleBetween(heading, _paintedHeading!) >= _repaintDegrees;
    if (!moved && status == _paintedStatus) return;
    setState(() {
      _paintedHeading = heading;
      _paintedStatus = status;
    });
  }

  void _update(AppSettings settings) {
    _applyDeclination(settings);
    setState(() => _settings = settings);
    unawaited(widget.settingsStore.save(settings));
    // A new city, calculation method or madhab means the scheduled adhan is
    // stale: rebuild it now rather than trust it until the next launch.
    unawaited(_syncAdhan());
  }

  /// Asks the checker whether a newer build exists.
  ///
  /// Swallows everything: a check that fails must leave the prayer screen
  /// exactly as it was, and the app must work with no network at all.
  Future<void> _checkForUpdate() async {
    try {
      final result = await widget.updateChecker.check(
        platform: _updatePlatform,
        currentVersion: widget.versionName,
        currentVersionCode: widget.versionCode,
      );
      final info = result.fold<UpdateInfo?>(
        onSuccess: (value) => value,
        onFailure: (_) => null,
      );
      if (info == null || !info.canUpdate) return;
      final code = info.latestVersionCode;
      final store = widget.updateNoticeStore;
      if (code != null && store != null) {
        final dismissed = await store.dismissedVersionCode();
        // Already answered for this build, or for a newer one: stay quiet.
        if (dismissed != null && dismissed >= code) return;
      }
      if (!mounted) return;
      setState(() => _pendingUpdate = info);
    } catch (_) {
      return;
    }
  }

  UpdatePlatform get _updatePlatform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => UpdatePlatform.ios,
    TargetPlatform.android => UpdatePlatform.android,
    _ => UpdatePlatform.web,
  };

  void _dismissUpdate() {
    final info = _pendingUpdate;
    if (info == null || !mounted) return;
    setState(() => _pendingUpdate = null);
    final code = info.latestVersionCode;
    final store = widget.updateNoticeStore;
    if (code != null && store != null) unawaited(store.dismiss(code));
  }

  Future<void> _openDownload(UpdateInfo info) async {
    final url =
        info.platformUrls[UpdatePlatform.android] ??
        info.platformUrls[UpdatePlatform.web];
    final open = widget.urlOpener;
    if (url != null && open != null) await open(url);
    // Tapping the link counts as answering this update: do not nag again
    // for the same version, even if the download is abandoned.
    _dismissUpdate();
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
      title: kAppNameAr,
      debugShowCheckedModeBanner: widget.showDebugBanner,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Both themes come from the stored setting, built before the first
      // frame, so the app never flashes light and then turns dark.
      theme: sakinaTheme(),
      darkTheme: sakinaTheme(brightness: Brightness.dark),
      themeMode: switch (settings?.theme ?? const AppSettings().theme) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.light => ThemeMode.light,
        ThemePreference.dark => ThemeMode.dark,
      },
      builder: (context, child) => _textSize(
        context,
        settings?.textSize ?? const AppSettings().textSize,
        child,
      ),
      home: settings == null
          ? const _LoadingScreen()
          : Directionality(
              textDirection: TextDirection.rtl,
              child: Stack(
                children: [
                  _PrayerShellHost(
                    settings: settings,
                    packs: _packs,
                    hadithLibrary:
                        widget.hadithLibrary ??
                        BundledHadithLibrary(load: _loadHadithAsset),
                    compassStatus: _compass.status,
                    headingDegrees: _compass.headingDegrees,
                    now: widget.now,
                    supportActions: widget.supportActions,
                    urlOpener:
                        widget.urlOpener ?? const PlatformUrlOpener().call,
                    versionName: widget.versionName,
                    adhanController: _adhan,
                    position: _position,
                    lastPositionStore: widget.lastPositionStore,
                    savedAyahStore: widget.savedAyahStore,
                    adhkarScreen: adhkar.AdhkarScreen(
                      repository: _adhkarRepository,
                      progressStore: _adhkarProgress,
                      arabicDigits: settings.arabicDigits,
                    ),
                    onSettingsChanged: _update,
                  ),
                  // The update surface sits on top of the running app and
                  // covers it without replacing it: dismissing it puts the
                  // person back exactly where they were.
                  if (_pendingUpdate case final update?)
                    Positioned.fill(
                      child: SakinaUpdateScreen(
                        currentVersion: widget.versionName,
                        latestVersion: update.latestVersion ?? '',
                        changelog: update.releaseNotes,
                        updateRequired: update.mustUpdate,
                        onOpenDownload: () => unawaited(_openDownload(update)),
                        onDismiss: _dismissUpdate,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// The app's own text size on top of the phone's font scale: a user who
/// already enlarged text in system settings keeps that, and the app's
/// setting multiplies it. Clamped so a large setting on top of a large
/// system scale cannot break the prayer list layout.
Widget _textSize(
  BuildContext context,
  TextSizePreference preference,
  Widget? child,
) {
  if (child == null) return const SizedBox.shrink();
  final media = MediaQuery.of(context);
  final system = media.textScaler.scale(14) / 14;
  final scale = (system * preference.scale).clamp(0.8, 2.0);
  return MediaQuery(
    data: media.copyWith(textScaler: TextScaler.linear(scale)),
    child: child,
  );
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(child: Text(kAppNameAr, style: SakinaType.display)),
    ),
  );
}

/// Holds the prayer controller and feeds its computed day into the
/// design-system shell: home gets the day's times in the chosen clock
/// format, qibla gets `qiblaBearingDegrees` plus the live heading.
class _PrayerShellHost extends StatefulWidget {
  const _PrayerShellHost({
    required this.settings,
    this.packs,
    required this.compassStatus,
    required this.headingDegrees,
    required this.onSettingsChanged,
    required this.supportActions,
    required this.urlOpener,
    required this.versionName,
    required this.adhanController,
    required this.adhkarScreen,
    this.now,
    required this.hadithLibrary,
    required this.position,
    this.lastPositionStore,
    this.savedAyahStore,
  });

  final AppSettings settings;

  /// The packs and the tafsir. Null leaves the library section out and the
  /// reader without a tafsir button.
  final PacksHost? packs;

  final BundledHadithLibrary hadithLibrary;
  final CompassStatus compassStatus;
  final double? headingDegrees;
  final DateTime Function()? now;

  /// One way in for every setting the screens change.
  final void Function(AppSettings settings) onSettingsChanged;

  final SupportActions supportActions;
  final UrlOpener urlOpener;
  final String versionName;

  /// The adhan switches and the schedule behind them.
  final adhan.AdhanController adhanController;

  /// The adhkar section, built by the app so the design system stays free
  /// of the corpus asset.
  final Widget adhkarScreen;

  /// Where the app was when it was last closed: the section and the mushaf
  /// page. Read once, then kept here as the reader moves.
  final LastPosition position;

  /// Where that position is written. Null keeps it in memory for this run
  /// only (tests).
  final LastPositionStore? lastPositionStore;

  /// Where the saved ayat live, handed to the Quran section.
  final SavedAyahStore? savedAyahStore;

  @override
  State<_PrayerShellHost> createState() => _PrayerShellHostState();
}

class _PrayerShellHostState extends State<_PrayerShellHost>
    with WidgetsBindingObserver {
  final _controller = createPrayerScheduleController();

  /// The position as it stands now: the shell is where a tab change and a
  /// page turn both land, so both are written from here.
  late LastPosition _position = widget.position;

  /// Remembers the section and the mushaf page the reader is on.
  ///
  /// Written on every change rather than at app close: Android can kill the
  /// process without a callback, and a position that never reached the disk
  /// is a position lost.
  void _remember({String? tab, int? page, int? surah}) {
    final next = LastPosition(
      tab: tab ?? _position.tab,
      quranPage: page ?? _position.quranPage,
      quranSurah: surah ?? _position.quranSurah,
    );
    if (next == _position) return;
    setState(() => _position = next);
    final store = widget.lastPositionStore;
    if (store != null) unawaited(store.save(next));
  }

  /// The stored section id as a tab. An id this build does not know (an
  /// older record, a section that left the bar) opens home.
  static SakinaTab _tabFor(String id) => SakinaTab.values.firstWhere(
    (tab) => tab.name == id,
    orElse: () => SakinaTab.home,
  );

  /// The hadith library this shell was given: the bundled one in the app,
  /// the test's own in tests. The collections load one book at a time from
  /// the package's assets.
  late final BundledHadithLibrary _hadithLibrary = widget.hadithLibrary;

  /// True once the bundled catalog is readable. The hadith tab is offered
  /// only then: a build without the dataset does not show an empty section,
  /// and a build with it shows the tab without any change here.
  bool _hadithAvailable = false;

  /// The books index, once the asset is on disk and open. Null until then,
  /// and null for good in a build without the asset: no index, no books tab.
  BooksIndex? _booksIndex;

  @override
  void initState() {
    super.initState();
    _probeHadithCatalog();
    _openBooksIndex();
    widget.adhanController.addListener(_onAdhanChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermissionState());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      // The app is leaving the foreground: whatever preview was playing
      // stops with it. A sound that outlives the screen it belongs to is
      // the app making noise the user cannot switch off.
      unawaited(widget.adhanController.stopPreview());
    }
    if (state == AppLifecycleState.resumed) {
      // The permission rows are read again when the app comes back: the
      // user may have changed them in the system settings while away.
      unawaited(_refreshPermissionState());
    }
  }

  void _onAdhanChanged() {
    if (mounted) setState(() {});
    unawaited(_refreshPermissionState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.adhanController.removeListener(_onAdhanChanged);
    super.dispose();
  }

  /// Opens the on-device books index: copies the asset on the first run,
  /// checks its digest, and opens it read-only. Nothing is fetched.
  Future<void> _openBooksIndex() async {
    final index = await BooksIndex.open();
    if (index == null) return;
    if (!mounted) {
      index.close();
      return;
    }
    setState(() => _booksIndex = index);
    _refreshPackIndexes();
  }

  /// Points the books search at exactly the indexes on the device: the
  /// bundled one plus one per installed book pack. Called when the index
  /// opens and after the library closes, so a pack installed or removed a
  /// moment ago is searched — or is not — right away.
  void _refreshPackIndexes() {
    final packs = widget.packs;
    final index = _booksIndex;
    if (packs == null || index == null) return;
    index.setPackIndexes(<String>[
      for (final pack in packs.manager.installedFiles(PackKind.books))
        pack.path,
    ]);
  }

  Future<void> _probeHadithCatalog() async {
    try {
      await _hadithLibrary.loadIndex();
    } on Object {
      return;
    }
    if (!mounted) return;
    setState(() => _hadithAvailable = true);
  }

  /// Opens the tafsir sheet for one ayah: the texts the device has, the
  /// ones it could have with their size, and the reader's stored choice
  /// already selected.
  Future<void> _openTafsir(Ayah ayah, String suraName) async {
    final packs = widget.packs;
    if (packs == null) return;
    final options = packs.options();
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش تفسير متاح على الجهاز.')),
      );
      return;
    }
    final initial = await packs.defaultEdition();
    if (!mounted) return;
    final reference = suraName.isEmpty
        ? 'آية ${ayah.number}'
        : 'سورة $suraName • آية ${ayah.number}';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SakinaTafsirSheet(
        reference: reference,
        options: options,
        initialId: initial,
        arabicDigits: widget.settings.arabicDigits,
        read: (editionId) => packs.textFor(
          editionId: editionId,
          sura: ayah.sura,
          aya: ayah.number,
        ),
        onMakeDefault: (editionId) => unawaited(
          packs.setDefaultEdition(editionId),
        ),
        onDownload: (_) => unawaited(_openLibrary()),
      ),
    );
  }

  /// Opens «المكتبة». The tafsir sheet and the settings row both land here.
  Future<void> _openLibrary() async {
    final packs = widget.packs;
    if (packs == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaLibraryScreen(
          manager: packs.manager,
          arabicDigits: widget.settings.arabicDigits,
        ),
      ),
    );
    // A pack may have been installed or removed: the sheet's list, the
    // credits and the books search all change with it, and the reader sees
    // the change without a restart.
    _refreshPackIndexes();
    if (mounted) setState(() {});
  }

  /// One credit line per tafsir on the device, from the text's own record:
  /// the author, the source, and the terms. A pack the reader installs
  /// later adds its line without a code change.
  List<String> _tafsirCredits() {
    final packs = widget.packs;
    final library = packs?.tafsir;
    if (packs == null || library == null) return const <String>[];
    return <String>[
      for (final edition in library.editions)
        _creditFor(edition),
    ];
  }

  static String _creditFor(TafsirEdition edition) {
    final parts = <String>[edition.nameAr];
    if (edition.authorAr.isNotEmpty) parts.add(edition.authorAr);
    final source = edition.source;
    if (source.isNotEmpty) {
      parts.add('المصدر: ${Uri.tryParse(source)?.host ?? source}');
    }
    return parts.join(' — ');
  }

  /// Shares the hadith and its source through the system share sheet. When no
  /// sheet can be shown the text goes to the clipboard, so the tap still ends
  /// with something the user can paste.
  Future<void> _shareHadith(String text) async {
    if (await shareHadithText(text)) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('اتنسخ نص الحديث مع مصدره — الصقه في أي تطبيق'),
      ),
    );
  }

  /// Opens the hadith's source link. When the device has nothing to open it
  /// with, says so instead of leaving the tap without an answer.
  Future<void> _openHadithSource(String url) async {
    if (await openHadithSource(url)) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('مش لاقي تطبيق يفتح الرابط ده')),
    );
  }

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
      asrFactor: widget.settings.madhab.asrFactor,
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
        asrFactor: widget.settings.madhab.asrFactor,
      );
      if (tomorrowInputs == null) {
        return _UnsupportedTimezone(city: city);
      }
      final tomorrow = _controller.refresh(tomorrowInputs);
      nextPrayer = '${prayerNameAr(Prayer.fajr)} (غدًا)';
      nextPrayerTime = clock(tomorrow, Prayer.fajr);
    }
    final settings = widget.settings;
    return SakinaShell(
      prayers: [
        for (final p in Prayer.values)
          PrayerEntry(
            prayerNameAr(p),
            clock(day, p),
            isNext: p == next,
            // The home screen shows the same state the settings screen
            // writes: a bell that is off while the switch is on would be
            // the app contradicting itself.
            // Stored choice AND the phone's answer: a bell that looks on
            // while the system refuses notifications would be a lie.
            notify:
                adhan.adhanPrayers.contains(p) &&
                widget.adhanController.preferences.isEnabled(p) &&
                _notificationsAllowed != false,
            onBellTap: adhan.adhanPrayers.contains(p)
                ? () => _toggleAdhan(
                    p.name,
                    !widget.adhanController.preferences.isEnabled(p),
                  )
                : null,
          ),
      ],
      nextPrayer: nextPrayer,
      nextPrayerTime: nextPrayerTime,
      cityName: city.nameAr,
      hijriLabel: format.hijri(
        HijriDate.fromGregorian(
          now,
          adjustmentDays: settings.hijriAdjustmentDays,
        ),
      ),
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
      initialTab: _tabFor(_position.tab),
      onTabSelected: (tab) {
        _remember(tab: tab.name);
        // A preview belongs to the settings screen: walking to another
        // section stops it instead of leaving it playing.
        if (tab.name != 'settings') {
          unawaited(widget.adhanController.stopPreview());
        }
      },
      quranScreen: QuranHost(
        savedStore: widget.savedAyahStore,
        lastPage: _position.quranPage,
        onPageChanged: (page, surah) => _remember(page: page, surah: surah),
        onTafsir: widget.packs == null ? null : _openTafsir,
      ),
      booksScreen: _booksIndex == null
          ? null
          : SakinaBooksAnswerScreen(
              onAsk: BooksAsker(
                search: (question) => _booksIndex!.search(question),
                answer: AnswerClient(
                  baseUrl: kAnswerBaseUrl,
                  token: kAnswerToken,
                  httpPost: const HttpAnswerPost().call,
                ),
              ).ask,
            ),
      hadithScreen: _hadithAvailable
          ? SakinaHadithSection(
              library: _hadithLibrary,
              savedStore: const SharedPreferencesHadithSavedStore(),
              onOpenSource: _openHadithSource,
              onShare: _shareHadith,
            )
          : null,
      onCitySelected: (id) =>
          widget.onSettingsChanged(settings.copyWith(cityId: id)),
      onClockFormatChanged: (use24Hour) =>
          widget.onSettingsChanged(settings.copyWith(use24Hour: use24Hour)),
      onDigitsChanged: (arabicDigits) => widget.onSettingsChanged(
        settings.copyWith(arabicDigits: arabicDigits),
      ),
      adhkarScreen: widget.adhkarScreen,
      onOpenLibrary: widget.packs == null ? null : _openLibrary,
      settingsValues: settingsValuesFor(
        settings: settings,
        city: city,
        appVersion: widget.versionName,
        tafsirCredits: _tafsirCredits(),
        adhanToggles: [
          for (final prayer in adhan.adhanPrayers)
            AdhanToggle(
              id: prayer.name,
              name: adhan.prayerLabelAr(prayer),
              on: widget.adhanController.preferences.isEnabled(prayer),
            ),
        ],
        adhanNote: _adhanNote,
        // No advanced books row: the index is on the device now, and there
        // is no address for a reader to set.
        booksServiceLabel: null,
        notificationsAllowed: _notificationsAllowed,
        exactAlarmsAllowed: _exactAlarmsAllowed,
        adhanSounds: [
          for (final sound in adhan.AdhanSound.values)
            // «تسجيلي» appears only once the user has a recording: a choice
            // that cannot work is worse than no choice.
            if (sound != adhan.AdhanSound.custom ||
                widget.adhanController.preferences.customRecordingId != null)
              SakinaChoice(
                id: sound.id,
                label: sound.labelAr,
                note: sound.noteAr,
                group: sound.groupAr,
              ),
        ],
        adhanSoundId: widget.adhanController.preferences.sound.id,
        adhanDurations: [
          for (final duration in adhan.AdhanDuration.values)
            SakinaChoice(
              id: duration.id,
              label: duration.labelAr,
              note: switch (duration) {
                adhan.AdhanDuration.ten => 'رنّة قصيرة تكفي تنبّهك',
                adhan.AdhanDuration.cut => 'نصف دقيقة — نفس الصوت المسجّل',
                adhan.AdhanDuration.full =>
                  'الأذان كامل (٢–٣ دقايق)، بيتنزّل مرة واحدة على الموبايل',
              },
            ),
        ],
        adhanDurationId: widget.adhanController.preferences.duration.id,
        downloadNote: _downloadNote,
        customSoundLabel: widget.adhanController.customSoundLabel,
        importError: widget.adhanController.importError,
      ),
      onAdhanToggle: _toggleAdhan,
      onAdhanSound: _setAdhanSound,
      onAdhanDuration: _setAdhanDuration,
      onPreviewAdhanSound: _previewAdhanSound,
      onRecordAdhan: _openRecorder,
      onImportAdhan: _importAdhan,
      onTestAdhan: _testAdhan,
      onOpenNotificationSettings: _openNotificationSettings,
      onOpenBatterySettings: _openBatterySettings,
      onRequestExactAlarms: _requestExactAlarms,
      onSettingsFieldTap: _openChoice,
      onOpenSupport: _openSupport,
      onOpenBixel: () => _openLink(kBixelUrl),
      onOpenFacebook: () => _openLink(kBixelFacebookUrl),
    );
  }

  /// One line under the notification switches, for a state the user has to
  /// know about. Null when there is nothing to say.
  String? get _adhanNote {
    final result = widget.adhanController.lastResult;
    // The switch state is stored; whether the phone lets the app notify is
    // read from the phone. When it is off, say so even before a sync.
    if (_notificationsAllowed == false &&
        widget.adhanController.preferences.anyEnabled) {
      return 'الإشعارات مقفولة من إعدادات النظام، فمفيش تنبيه هيوصل. '
          'اختياراتك محفوظة، ولما تسمح بها من إعدادات التطبيق التنبيه يرجع.';
    }
    if (result == null) return null;
    if (result.isBlockedByPermission) {
      return 'الإشعارات مقفولة من إعدادات النظام، فمفيش تنبيه هيوصل. '
          'اختياراتك محفوظة، ولما تسمح بها من إعدادات التطبيق التنبيه يرجع.';
    }
    if (result.didWork && !result.exact) {
      return 'النظام مش سامح بمنبهات دقيقة، فالتنبيه ممكن يتأخر دقايق.';
    }
    if (result.scheduled > 0) {
      final sound = widget.adhanController.preferences.sound.labelAr;
      return '${result.scheduled} تنبيه مجدول، بصوت «$sound».';
    }
    return null;
  }

  /// Writes one prayer's switch through the adhan controller, which saves
  /// it, asks for notification permission at the moment it is switched on,
  /// and rebuilds the schedule.
  Future<void> _toggleAdhan(String prayerId, bool on) async {
    for (final prayer in adhan.adhanPrayers) {
      if (prayer.name != prayerId) continue;
      final result = await widget.adhanController.setPrayer(
        prayer,
        on,
        city: cityForSettings(widget.settings),
        configKey: widget.settings.configKey,
      );
      await _refreshPermissionState();
      // Switched on, but the phone refuses to notify: take the user to the
      // one screen where that is fixed, instead of leaving a switch that
      // looks on and a phone that stays quiet.
      if (on && result.isBlockedByPermission) {
        await widget.adhanController.openNotificationSettings();
        await _refreshPermissionState();
      }
      return;
    }
  }

  /// Whether the OS lets this app notify, and use exact alarms. Null until
  /// the answer comes back, so the row says "checking" rather than showing
  /// a wrong state.
  bool? _notificationsAllowed;
  bool? _exactAlarmsAllowed;

  Future<void> _refreshPermissionState() async {
    final controller = widget.adhanController;
    final bool allowed;
    final bool exact;
    try {
      allowed = await controller.notificationsAllowed();
      exact = await controller.canScheduleExactAlarms();
    } catch (_) {
      // A platform that cannot answer (no plugin host, an unsupported
      // build) leaves the row saying "checking" rather than a wrong state.
      return;
    }
    if (!mounted) return;
    final wasAllowed = _notificationsAllowed;
    final wasExact = _exactAlarmsAllowed;
    if (allowed == wasAllowed && exact == wasExact) return;
    setState(() {
      _notificationsAllowed = allowed;
      _exactAlarmsAllowed = exact;
    });
    // The phone allows now what it refused before. The sync that ran while
    // it was refused scheduled nothing, so the schedule is rebuilt here
    // instead of waiting for the next toggle or the next day.
    final justAllowed =
        (wasAllowed == false && allowed) || (wasExact == false && exact);
    if (justAllowed && widget.adhanController.preferences.anyEnabled) {
      unawaited(
        widget.adhanController.sync(
          city: cityForSettings(widget.settings),
          configKey: widget.settings.configKey,
        ),
      );
    }
  }

  /// Saves the chosen sound, rebuilds the schedule on its channel, and
  /// previews it in the app.
  ///
  /// No notification is posted here: its sound rings for as long as the
  /// alert does, so tapping through the list left the first sound playing
  /// over the second. The explicit «جرّب إشعار الآن» row is what posts one.
  Future<void> _setAdhanSound(String soundId) async {
    await widget.adhanController.setSound(
      adhan.AdhanSound.fromId(soundId),
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    await _refreshPermissionState();
  }

  /// What the download of a full recording is doing, when one is running or
  /// when it failed. Null when there is nothing to say.
  String? get _downloadNote {
    final controller = widget.adhanController;
    final error = controller.downloadError;
    if (error != null) return error;
    final progress = controller.downloadProgress;
    if (progress == null) return null;
    return 'جاري التنزيل… ${(progress * 100).round()}٪';
  }

  /// Saves how long the alert rings. «الأذان كامل» downloads the recording
  /// first, and stays on the cut if the download does not arrive intact.
  Future<void> _setAdhanDuration(String durationId) async {
    await widget.adhanController.setDuration(
      adhan.AdhanDuration.fromId(durationId),
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    await _refreshPermissionState();
  }

  Future<void> _testAdhan() => widget.adhanController.testNotification();

  Future<void> _previewAdhanSound(String soundId) =>
      widget.adhanController.previewSound(adhan.AdhanSound.fromId(soundId));

  Future<void> _importAdhan() async {
    await widget.adhanController.importAdhan(
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    if (mounted) setState(() {});
  }

  /// Records the user's own adhan. Kept in a dialog so the whole flow — ask
  /// for the microphone, record, hear it, keep it or throw it away — is one
  /// place the user can leave.
  Future<void> _openRecorder() async {
    final controller = widget.adhanController;
    var message = '';
    var recording = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('سجّل أذانك'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'سجّل الأذان بصوتك، وهيتحفظ على الموبايل وبس. '
                'أفضل تسجيل بيبقى في مكان هادي.',
              ),
              if (message.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(message),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                if (recording) {
                  await controller.stopRecordingAndUse(
                    city: cityForSettings(widget.settings),
                    configKey: widget.settings.configKey,
                  );
                  recording = false;
                  setLocal(() => message = 'اتحفظ، وبقى هو صوت التنبيه.');
                  return;
                }
                final started = await controller.startRecording();
                recording = started;
                setLocal(
                  () => message = started
                      ? 'بيسجّل… دوس «وقّف واستخدم» لما تخلص.'
                      : 'المايك مرفوض. اسمح له من إعدادات التطبيق وبعدين جرّب تاني.',
                );
              },
              child: Text(recording ? 'وقّف واستخدم' : 'ابدأ التسجيل'),
            ),
            TextButton(
              onPressed: () => controller.playRecording(),
              child: const Text('اسمع'),
            ),
            TextButton(
              onPressed: () async {
                await controller.deleteRecording(
                  city: cityForSettings(widget.settings),
                  configKey: widget.settings.configKey,
                );
                setLocal(() => message = 'اتمسح، ورجعنا لصوت «تنبيه قصير».');
              },
              child: const Text('امسح'),
            ),
            TextButton(
              onPressed: () => controller.openAppSettings(),
              child: const Text('إعدادات التطبيق'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openNotificationSettings() async {
    await widget.adhanController.openNotificationSettings();
    await _refreshPermissionState();
  }

  Future<void> _openBatterySettings() =>
      widget.adhanController.openBatterySettings();

  Future<void> _requestExactAlarms() async {
    await widget.adhanController.requestExactAlarms();
    await _refreshPermissionState();
  }

  Future<void> _openChoice(SettingsField field) async {
    if (field == SettingsField.booksService) {
      await _openBooksService();
      return;
    }
    final options = choicesFor(field);
    if (options.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaChoiceScreen(
          title: _fieldTitle(field),
          options: options,
          selectedId: _selectedId(field, widget.settings),
          onSelect: (id) =>
              widget.onSettingsChanged(applyChoice(field, id, widget.settings)),
        ),
      ),
    );
  }

  /// The advanced row: the books search address. Saving it stores the value
  /// and the shell rebuilds with the tab, without a restart.
  Future<void> _openBooksService() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaTextEntryScreen(
          title: 'خدمة البحث في الكتب',
          initialValue: widget.settings.booksServiceUrl,
          hint: 'https://…',
          help:
              'عنوان خدمة البحث في الكتب. سيبه فاضي لو مش عايز '
              'قسم البحث في الكتب يظهر خالص.',
          onSave: (value) => widget.onSettingsChanged(
            widget.settings.copyWith(booksServiceUrl: value),
          ),
        ),
      ),
    );
  }

  static String _fieldTitle(SettingsField field) => switch (field) {
    SettingsField.city => 'اختيار المدينة',
    SettingsField.method => 'طريقة الحساب',
    SettingsField.madhab => 'المذهب (العصر)',
    SettingsField.theme => 'المظهر',
    SettingsField.textSize => 'حجم الخط',
    SettingsField.hijriAdjustment => 'التاريخ الهجري',
    SettingsField.booksService => 'خدمة البحث في الكتب',
  };

  static String _selectedId(SettingsField field, AppSettings settings) =>
      switch (field) {
        SettingsField.city => settings.cityId,
        SettingsField.method => settings.configKey,
        SettingsField.madhab => settings.madhab.name,
        SettingsField.theme => settings.theme.name,
        SettingsField.textSize => settings.textSize.name,
        SettingsField.hijriAdjustment => '${settings.hijriAdjustmentDays}',
        SettingsField.booksService => settings.booksServiceUrl,
      };

  /// Opens the studio's site from the credit in settings. When the phone has
  /// nothing to open a link with, the row says so instead of swallowing the
  /// tap.
  Future<void> _openLink(String url) async {
    final ok = await widget.urlOpener(Uri.parse(url));
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('مش لاقي تطبيق يفتح الرابط ده')),
    );
  }

  Future<void> _openSupport() async {
    final actions = widget.supportActions;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => SakinaSupportScreen(
          email: kSupportEmail,
          onContact: () =>
              _run(routeContext, actions.email, failure: 'مفيش تطبيق بريد'),
          onShare: () => _run(
            routeContext,
            actions.share,
            // The share sheet is missing: put the text on the clipboard so
            // the tap still leaves the person with something to paste.
            onFailure: () async {
              await Clipboard.setData(const ClipboardData(text: kShareText));
              return 'مفيش تطبيق للمشاركة، والنص اتنسخ. الصقه في أي مكان.';
            },
          ),
        ),
      ),
    );
  }

  /// Runs one support action and says so when the phone has nothing to
  /// open it with, instead of a tap that does nothing.
  Future<void> _run(
    BuildContext routeContext,
    Future<bool> Function() action, {
    String? failure,
    Future<String> Function()? onFailure,
  }) async {
    final ok = await action();
    if (ok || !routeContext.mounted) return;
    final message = onFailure == null ? (failure ?? '') : await onFailure();
    if (message.isEmpty || !routeContext.mounted) return;
    ScaffoldMessenger.of(routeContext)
        .showSnackBar(SnackBar(content: Text(message)));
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
              const Text(kAppNameAr, style: SakinaType.display),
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
