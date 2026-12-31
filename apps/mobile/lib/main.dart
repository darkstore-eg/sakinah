import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart' as adhkar;
import 'package:path_provider/path_provider.dart';
import 'package:sakina_adhan/sakina_adhan.dart' as adhan;
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_hadith/sakina_hadith.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:sakina_quran/quran.dart' show SavedAyahStore;
import 'package:sakina_update/sakina_update.dart';

import 'src/announcement_notifier.dart';
import 'src/answer_config.dart';
import 'src/app_version.dart';
import 'src/books_index.dart';
import 'src/books_service.dart';
import 'src/compass_source.dart';
import 'src/hadith_actions.dart';
import 'src/hadith_saved_store.dart';
import 'src/last_position_store.dart';
import 'src/quran_host.dart';
import 'src/quran_saved_store.dart';
import 'src/remote_config.dart';
import 'src/remote_config_controller.dart';
import 'src/remote_config_source.dart';
import 'src/remote_config_store.dart';
import 'src/remote_config_view.dart';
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
      remoteConfig: RemoteConfigController(
        store: SharedPreferencesRemoteConfigStore(),
        fetch: HttpRemoteConfigFetcher().call,
        url: Uri.parse(remoteConfigUrl),
      ),
      announcementNotifier: LocalAnnouncementNotifier(),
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
    this.remoteConfig,
    this.announcementNotifier = const SilentAnnouncementNotifier(),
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

  /// The remote config: announcements, feature flags, the minimum version
  /// and the maintenance notice. Null means this build reads no config and
  /// runs with every feature on (tests, and any build without storage).
  final RemoteConfigController? remoteConfig;

  /// Raises the one local notification an announcement can ask for.
  final AnnouncementNotifier announcementNotifier;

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

  /// The remote config in hand. Empty until the cache or the network
  /// answers, and empty for good in a build with no config: every feature
  /// is on in it, so nothing disappears on a failed read.
  RemoteConfig _remote = RemoteConfig.empty;

  /// What this device has already shown and dismissed.
  Set<String> _seenAnnouncementIds = <String>{};

  /// What already raised its local notification, so `notify: true` rings
  /// once and not on every launch.
  Set<String> _notifiedAnnouncementIds = <String>{};

  /// The section on screen, by name. The announcement banner sits on home
  /// only, so the shell reports every move.
  String _tabId = 'home';

  /// The update screen opened from the minimum-version banner.
  bool _showRemoteUpdate = false;

  /// The app's navigator. The announcement details are pushed from this
  /// State, which sits above the MaterialApp, so it has to reach the
  /// navigator the MaterialApp builds rather than look for one above it.
  final _navigatorKey = GlobalKey<NavigatorState>();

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
    unawaited(_startRemoteConfig());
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

  /// Reads the remote config: the cache first, then one fetch when the
  /// cache is missing or older than six hours.
  ///
  /// Swallows everything. A config that cannot be read leaves the app
  /// exactly as it was: every feature on, nothing announced.
  Future<void> _startRemoteConfig() async {
    final controller = widget.remoteConfig;
    if (controller == null) return;
    controller.onChanged = () {
      if (!mounted) return;
      setState(() => _remote = controller.config);
    };
    try {
      final store = controller.store;
      final seen = await store.seenAnnouncementIds();
      final notified = await store.notifiedAnnouncementIds();
      if (!mounted) return;
      setState(() {
        _seenAnnouncementIds = seen;
        _notifiedAnnouncementIds = notified;
      });
      await controller.load();
      if (!mounted) return;
      setState(() => _remote = controller.config);
      await _notifyUnseenAnnouncements();
    } catch (_) {
      return;
    }
  }

  /// The maintenance notice, when the config file carries one.
  String? get _maintenanceMessage => _remote.maintenanceMessage;

  /// True when this build is below the version the config file allows.
  bool get _remoteUpdateRequired => _remote.requiresUpdate(widget.versionCode);

  /// The newest announcement this device has not shown yet.
  Announcement? get _topAnnouncement {
    final unseen = _remote.unseenAnnouncements(_seenAnnouncementIds);
    return unseen.isEmpty ? null : unseen.first;
  }

  /// The one banner that sits above home: the update notice when this build
  /// is too old, otherwise the newest unseen announcement.
  Widget? get _homeBanner {
    if (_tabId != 'home') return null;
    if (_remoteUpdateRequired) {
      return RemoteUpdateBanner(
        onOpen: () => setState(() => _showRemoteUpdate = true),
      );
    }
    final announcement = _topAnnouncement;
    if (announcement == null) return null;
    return RemoteAnnouncementBanner(
      announcement: announcement,
      onOpen: () => _openAnnouncement(announcement),
      onDismiss: () => _dismissAnnouncement(announcement),
    );
  }

  /// Shows an announcement's details and records that it was seen.
  void _openAnnouncement(Announcement announcement) {
    _markSeen(announcement);
    final opener = widget.urlOpener;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (routeContext) => RemoteAnnouncementScreen(
            announcement: announcement,
            onClose: () => Navigator.of(routeContext).pop(),
            onOpenLink: opener == null ? null : (url) => unawaited(opener(url)),
          ),
        ),
      ),
    );
  }

  void _dismissAnnouncement(Announcement announcement) =>
      _markSeen(announcement);

  /// Hides the banner for good: the id is written before the rebuild, so a
  /// failed write costs one more showing, never a loop.
  void _markSeen(Announcement announcement) {
    if (!mounted) return;
    setState(
      () => _seenAnnouncementIds = {..._seenAnnouncementIds, announcement.id},
    );
    final store = widget.remoteConfig?.store;
    if (store != null) unawaited(store.markAnnouncementSeen(announcement.id));
  }

  /// Raises the local notification for every announcement that asked for
  /// one, once. A notification that fails changes nothing: the banner is
  /// still there.
  Future<void> _notifyUnseenAnnouncements() async {
    final unseen = _remote.unseenAnnouncements(_seenAnnouncementIds);
    final store = widget.remoteConfig?.store;
    for (final announcement in unseen) {
      if (!announcement.notify) continue;
      if (_notifiedAnnouncementIds.contains(announcement.id)) continue;
      _notifiedAnnouncementIds = {..._notifiedAnnouncementIds, announcement.id};
      if (store != null) {
        unawaited(store.markAnnouncementNotified(announcement.id));
      }
      try {
        await widget.announcementNotifier.notify(announcement);
      } catch (_) {
        // A refused permission or a missing plugin is not an app error.
        continue;
      }
    }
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
          : _maintenanceMessage != null
          ? MaintenanceScreen(message: _maintenanceMessage!)
          : Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: [
                  if (_homeBanner case final banner?)
                    SafeArea(bottom: false, child: banner),
                  Expanded(
                    child: Stack(
                      children: [
                        _PrayerShellHost(
                          settings: settings,
                          remoteConfig: _remote,
                          onTabChanged: (tab) {
                            if (tab == _tabId) return;
                            setState(() => _tabId = tab);
                          },
                          hadithLibrary:
                              widget.hadithLibrary ??
                              BundledHadithLibrary(load: _loadHadithAsset),
                          compassStatus: _compass.status,
                          headingDegrees: _compass.headingDegrees,
                          now: widget.now,
                          supportActions: widget.supportActions,
                          urlOpener:
                              widget.urlOpener ??
                              const PlatformUrlOpener().call,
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
                              onOpenDownload: () =>
                                  unawaited(_openDownload(update)),
                              onDismiss: _dismissUpdate,
                            ),
                          ),
                        if (_showRemoteUpdate)
                          Positioned.fill(
                            child: SakinaUpdateScreen(
                              currentVersion: widget.versionName,
                              latestVersion: 'أحدث نسخة',
                              updateRequired: true,
                              onOpenDownload: _pendingUpdate == null
                                  ? null
                                  : () => unawaited(
                                      _openDownload(_pendingUpdate!),
                                    ),
                              onDismiss: () =>
                                  setState(() => _showRemoteUpdate = false),
                            ),
                          ),
                      ],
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
    required this.remoteConfig,
    this.onTabChanged,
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

  /// The remote config in hand: it decides whether the books section is
  /// offered at all. An empty config offers everything.
  final RemoteConfig remoteConfig;

  /// Reports the section the reader moved to. The announcement banner
  /// lives on home, so the app has to know when home is the section on
  /// screen.
  final void Function(String tab)? onTabChanged;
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

class _PrayerShellHostState extends State<_PrayerShellHost> {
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
    if (tab != null) widget.onTabChanged?.call(tab);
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
    unawaited(_refreshPermissionState());
  }

  void _onAdhanChanged() {
    if (mounted) setState(() {});
    unawaited(_refreshPermissionState());
  }

  @override
  void dispose() {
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
          PrayerEntry(prayerNameAr(p), clock(day, p), isNext: p == next),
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
      onTabSelected: (tab) => _remember(tab: tab.name),
      quranScreen: QuranHost(
        savedStore: widget.savedAyahStore,
        lastPage: _position.quranPage,
        onPageChanged: (page, surah) => _remember(page: page, surah: surah),
      ),
      booksScreen:
          _booksIndex == null ||
              !widget.remoteConfig.isEnabled(RemoteFlags.booksSearch)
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
      settingsValues: settingsValuesFor(
        settings: settings,
        city: city,
        appVersion: widget.versionName,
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
      await widget.adhanController.setPrayer(
        prayer,
        on,
        city: cityForSettings(widget.settings),
        configKey: widget.settings.configKey,
      );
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
    if (allowed == _notificationsAllowed && exact == _exactAlarmsAllowed) {
      return;
    }
    setState(() {
      _notificationsAllowed = allowed;
      _exactAlarmsAllowed = exact;
    });
  }

  /// Saves the chosen sound, rebuilds the schedule on its channel, and plays
  /// it once so the user hears the choice instead of guessing.
  Future<void> _setAdhanSound(String soundId) async {
    await widget.adhanController.setSound(
      adhan.AdhanSound.fromId(soundId),
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    await widget.adhanController.testNotification();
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
