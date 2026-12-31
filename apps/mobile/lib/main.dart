import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_adhkar/sakina_adhkar.dart' as adhkar;
import 'package:path_provider/path_provider.dart';
import 'package:sakina_adhan/sakina_adhan.dart' as adhan;
import 'package:sakina_asma/sakina_asma.dart' as asma;
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_content_packs/sakina_content_packs.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_fasting/sakina_fasting.dart' as fasting;
import 'package:sakina_hadith/sakina_hadith.dart';
import 'package:sakina_heart/sakina_heart.dart' as heart;
import 'package:sakina_home_widget/sakina_home_widget.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';
import 'package:sakina_quran/quran.dart' show Ayah, SavedAyahStore;
import 'package:sakina_update/sakina_update.dart';
import 'package:sakina_zakat/sakina_zakat.dart' as zakat;

import 'src/announcement_notifier.dart';
import 'src/answer_config.dart';
import 'src/app_version.dart';
import 'src/books_index.dart';
import 'src/books_service.dart';
import 'src/compass_source.dart';
import 'src/fasting_notifier.dart';
import 'src/hadith_actions.dart';
import 'src/hadith_saved_store.dart';
import 'src/last_position_store.dart';
import 'src/packs_host.dart';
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
import 'src/update_controller.dart';
import 'src/update_installer.dart';
import 'src/update_notifier.dart';
import 'src/update_source.dart';
import 'src/url_opener.dart';

/// The published pages the settings screen opens. They are hosted with the
/// studio's own site, so they change when it does, and the app never carries
/// a copy of a legal text that could drift from the published one.
const String kPrivacyUrl = 'https://bixel-studio.pages.dev/privacy';
const String kTermsUrl = 'https://bixel-studio.pages.dev/terms';

/// The subject line each mail row opens with.
const String kContactSubject = 'سكينة — تواصل';
const String kContributeSubject = 'مساهمة في سكينة';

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
      updateInstaller: PlatformUpdateInstaller(),
      remoteConfig: RemoteConfigController(
        store: SharedPreferencesRemoteConfigStore(),
        fetch: HttpRemoteConfigFetcher().call,
        url: Uri.parse(remoteConfigUrl),
      ),
      announcementNotifier: LocalAnnouncementNotifier(),
      updateNotifier: LocalUpdateNotifier(),
      urlOpener: const PlatformUrlOpener().call,
      lastPositionStore: const SharedPreferencesLastPositionStore(),
      savedAyahStore: const SharedPreferencesSavedAyahStore(),
      homeWidget: const PlatformHomeWidgetSync(),
    ),
  );
}

class SakinaApp extends StatefulWidget {
  const SakinaApp({
    super.key,
    required this.updateChecker,
    required this.settingsStore,
    this.compassSource,
    this.updateInstaller,
    this.remoteConfig,
    this.announcementNotifier = const SilentAnnouncementNotifier(),
    this.updateNotifier = const SilentUpdateNotifier(),
    this.urlOpener,
    this.versionName = appVersionName,
    this.versionCode = appVersionCode,
    this.supportActions = const SupportActions(),
    this.now,
    this.hadithLibrary,
    this.showDebugBanner = true,
    this.lastPositionStore,
    this.savedAyahStore,
    this.homeWidget,
  });

  final UpdateChecker updateChecker;

  /// The home-screen widget's record. Null where there is no home screen to
  /// fill (tests, the web app): the app then simply never pushes one.
  final HomeWidgetSync? homeWidget;

  /// The one notice a finished download raises.
  final UpdateNotifier updateNotifier;

  /// Downloads an update and hands it to the system installer. Null on a
  /// build that cannot install one (tests, and every platform but Android),
  /// and the row then offers the download link instead.
  final UpdateInstaller? updateInstaller;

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

class _SakinaAppState extends State<SakinaApp> {
  static const _noSensorAfter = Duration(seconds: 3);

  AppSettings? _settings;

  /// Where the app was last time. Starts at home and no page: a first run
  /// has no history, and the screen that asks for it says so.
  LastPosition _position = const LastPosition();

  /// Asks the shell to open a section, when a notification was tapped.
  final _tabRequests = StreamController<SakinaTab>.broadcast();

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

  /// The live heading, published to the qibla screen on its own.
  ///
  /// The needle listens to this instead of the shell rebuilding for every
  /// sample; see [_repaintIfStatusChanged].
  final _heading = ValueNotifier<double?>(null);

  /// The status the screen was last built with.
  CompassStatus? _paintedStatus;

  /// The adhkar section's text and today's counter. The corpus is read
  /// lazily, the first time the tab is opened, so app start never touches
  /// the 184 KB asset.
  final _adhkarRepository = adhkar.AssetAdhkarRepository();
  final _adhkarProgress = adhkar.AdhkarProgressStore(
    store: adhkar.SharedPreferencesKeyValueStore(),
    clock: DateTime.now,
  );

  /// مرآة القلب وبوصلة الخير. Both records live in this device's own
  /// storage: no account, no server, and nothing sent anywhere.
  late final heart.MirrorStore _mirrorStore = heart.MirrorStore(
    store: heart.SharedPreferencesKeyValueStore(),
    clock: _heartClock,
  );
  late final heart.CompassStore _compassStore = heart.CompassStore(
    store: heart.SharedPreferencesKeyValueStore(),
    clock: _heartClock,
  );

  /// The clock the heart records count days by, and the one the app's
  /// tests and screenshots freeze.
  DateTime _heartClock() => widget.now?.call() ?? DateTime.now();

  /// The fasting section's record: the reminder switch, its hour, and the
  /// days the person marked for themselves. On this device only.
  final _fastingPreferences = fasting.FastingPreferencesStore(
    store: fasting.SharedPreferencesKeyValueStore(),
  );

  /// The one local notification the fasting section schedules. It writes
  /// its own plan into the same storage, so a second launch never leaves
  /// yesterday's reminders ringing.
  late final FastingNotifier _fastingNotifier = FastingNotifier(
    clock: _heartClock,
  );

  /// The content packs and the tafsir. Null until the directories are
  /// ready, and null for good when the device gives the app no writable
  /// directory: the app then has no library and no tafsir, and says so,
  /// instead of a section that fails on the first tap.
  PacksHost? _packs;

  /// The adhan switches and the schedule behind them. One controller for
  /// the whole app: the settings rows read it and write through it.
  late final adhan.AdhanController _adhan = _createAdhanController();

  /// One notification gateway for the whole app: the adhan alerts and the
  /// adhkar reminders are the same plugin, the same channels and the same
  /// permission. A second plugin instance would ask twice and could not see
  /// the first one's scheduled notifications.
  late final adhan.FlutterLocalNotificationsGateway _notifications =
      adhan.FlutterLocalNotificationsGateway();

  adhan.AdhanController _createAdhanController() {
    final store = adhan.SharedPreferencesKeyValueStore();
    final preferencesStore = adhan.AdhanPreferencesStore(store: store);
    return adhan.AdhanController(
      preferencesStore: preferencesStore,
      scheduler: adhan.AdhanScheduler(
        gateway: _notifications,
        preferencesStore: preferencesStore,
        store: store,
        clock: DateTime.now,
        offsetMinutesFor: adhan.tzUtcOffsetMinutes,
        // A month ahead, not a week: the schedule is only rebuilt when the
        // app is opened, so a week-long plan means a person who does not
        // open the app for eight days has no adhan at all until they do.
        // 5 prayers x 30 days = 150 pending alerts, well under Android's
        // 500-alarm limit per app.
        planner: const adhan.AdhanPlanner(daysAhead: 30),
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

  /// The two adhkar reminders: the same gateway as the adhan alerts, their
  /// own settings, their own schedule.
  late final adhan.AdhkarReminderController _adhkarReminders =
      _createAdhkarReminderController();

  adhan.AdhkarReminderController _createAdhkarReminderController() {
    final store = adhan.SharedPreferencesKeyValueStore();
    return adhan.AdhkarReminderController(
      preferencesStore: adhan.AdhkarReminderStore(store: store),
      scheduler: adhan.AdhkarReminderScheduler(
        gateway: _notifications,
        preferencesStore: adhan.AdhkarReminderStore(store: store),
        store: store,
        clock: DateTime.now,
        offsetMinutesFor: adhan.tzUtcOffsetMinutes,
        // Same reason as the adhan plan: a week of reminders is a week of
        // reminders, and the app is not opened every week.
        planner: const adhan.AdhkarReminderPlanner(daysAhead: 30),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _startCompass();
    // A tapped reminder opens the adhkar section. Nothing is checked at
    // launch: the update row in settings is the only thing that asks.
    unawaited(_listenForNotificationTaps());
    // Never awaited by the UI: the app is usable before, during and after.
    unawaited(_startRemoteConfig());
    unawaited(_startFastingReminders());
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
    unawaited(_startAdhkarReminders());
    unawaited(_openPacks());
    unawaited(_startHomeWidget());
  }

  /// The home-screen widget, on launch and after every settings change.
  ///
  /// The widget never computes a time: the app hands it the coming weeks of
  /// the same times it shows itself, so the two cannot disagree. A build with
  /// no platform side (tests, web) has no widget and this does nothing.
  Future<void> _pushHomeWidget([AppSettings? settings]) async {
    final sync = widget.homeWidget;
    final current = settings ?? _settings;
    if (sync == null || current == null) return;
    final payload = buildWidgetPayload(
      settings: current,
      now: widget.now?.call() ?? DateTime.now(),
    );
    // Null means this build cannot resolve the city's timezone: the widget
    // keeps the times it already has rather than showing another city's.
    if (payload == null) return;
    await sync.push(payload);
  }

  /// Fills the widget, and honours the one thing a widget tap asks for: open
  /// on the home screen, not on whichever tab was open last.
  Future<void> _startHomeWidget() async {
    final sync = widget.homeWidget;
    if (sync == null) return;
    if (await sync.consumeLaunchRequest() && !_tabRequests.isClosed) {
      _tabRequests.add(SakinaTab.home);
    }
    await _pushHomeWidget();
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
      // The switches can be on while the phone refuses to notify: turned on
      // by a build that never asked, or the dialog was dismissed once. Ask
      // here as well as on the switch, so an alert the person asked for is
      // never silently off. Android shows the dialog once and remembers a
      // refusal, so this cannot nag.
      await _syncAdhan(requestPermission: _adhan.preferences.anyEnabled);
    } on Object {
      // The switches stay off and the settings note says nothing.
    }
  }

  Future<void> _syncAdhan({bool requestPermission = false}) async {
    final settings = _settings;
    if (settings == null || !_adhan.loaded) return;
    try {
      await _adhan.sync(
        city: cityForSettings(settings),
        configKey: settings.configKey,
        requestPermission: requestPermission,
      );
      if (!mounted) return;
      setState(() {});
    } on Object {
      // The app keeps working without notifications. The controller keeps
      // the reason, and the settings note shows it: a schedule that was
      // never built is the one failure the person has to be told about.
      if (!mounted) return;
      setState(() {});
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
        _repaintIfStatusChanged();
      }
    });
    _samples = source.samples.listen(
      (sample) {
        if (!mounted) return;
        _compass.addSample(sample, at: _clock.elapsed);
        _repaintIfStatusChanged();
      },
      onError: (Object _) {
        if (!mounted) return;
        _compass.markUnavailable();
        _repaintIfStatusChanged();
      },
    );
  }

  /// Publishes the heading and rebuilds the shell only when the compass has
  /// something other than a new angle to show.
  ///
  /// A magnetometer sample arrives about fifteen times a second, and every
  /// one of them used to rebuild the whole shell: the prayer times, the Hijri
  /// date and the city lookup all over again. That work is what made the
  /// needle stutter. The angle now goes straight to the needle through
  /// [_heading]; the shell rebuilds only when the status changes, because
  /// that is what the message under the dial is made of.
  void _repaintIfStatusChanged() {
    _heading.value = _compass.headingDegrees;
    final status = _compass.status;
    if (status == _paintedStatus) return;
    setState(() => _paintedStatus = status);
  }

  void _update(AppSettings settings) {
    _applyDeclination(settings);
    setState(() => _settings = settings);
    unawaited(widget.settingsStore.save(settings));
    // A new city, calculation method or madhab means the scheduled adhan is
    // stale: rebuild it now rather than trust it until the next launch. The
    // widget reads the same settings, so it is rebuilt from the same place.
    unawaited(_syncAdhan());
    // The fasting reminder follows the same rule: a new city or a new Hijri
    // correction moves the days it announces.
    unawaited(_startFastingReminders());
    unawaited(_pushHomeWidget(settings));
  }

  /// Opens the adhkar section when the person taps a reminder, including
  /// the tap that launched the app.
  Future<void> _listenForNotificationTaps() async {
    final launch = await _notifications.launchPayload();
    if (launch != null &&
        adhan.AdhkarReminderOccurrence.kindFromPayload(launch) != null) {
      _tabRequests.add(SakinaTab.adhkar);
    }
    _taps = _notifications.notificationTaps.listen((payload) {
      if (adhan.AdhkarReminderOccurrence.kindFromPayload(payload) == null) {
        return;
      }
      if (!_tabRequests.isClosed) _tabRequests.add(SakinaTab.adhkar);
    });
  }

  StreamSubscription<String>? _taps;

  /// Loads the two reminder settings and rebuilds their schedule. Every
  /// failure is swallowed, exactly like the adhan one: a notification
  /// problem must never stop the app opening.
  Future<void> _startAdhkarReminders() async {
    try {
      await _adhkarReminders.load();
      final settings = _settings;
      if (settings == null || !mounted) return;
      await _adhkarReminders.sync(
        city: cityForSettings(settings),
        configKey: settings.configKey,
      );
      if (!mounted) return;
      setState(() {});
    } on Object {
      // The reminders stay off; the settings rows still show their state.
    }
  }

  /// Rebuilds the fasting reminder from the stored record. Every failure is
  /// swallowed: a notification problem must never stop the app opening, and
  /// the section itself works without notifications.
  Future<void> _startFastingReminders() async {
    try {
      final preferences = await _fastingPreferences.load();
      final settings = _settings;
      if (settings == null || !mounted) return;
      await _fastingNotifier.sync(
        preferences: preferences,
        timezoneId: cityForSettings(settings).timezoneId,
        hijriAdjustmentDays: settings.hijriAdjustmentDays,
      );
    } on Object {
      // The reminder stays unscheduled; the screen still shows its switch.
    }
  }

  /// The fasting screen changed something: write the schedule now, and ask
  /// for notification permission only when the person just switched the
  /// reminder on.
  Future<void> _onFastingPreferencesChanged(
    fasting.FastingPreferences preferences,
  ) async {
    final settings = _settings;
    if (settings == null) return;
    try {
      await _fastingNotifier.sync(
        preferences: preferences,
        timezoneId: cityForSettings(settings).timezoneId,
        hijriAdjustmentDays: settings.hijriAdjustmentDays,
        requestPermission: preferences.reminderEnabled,
      );
    } on Object {
      // As above: the switch keeps its state on screen.
    }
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
        // The update row in settings is where a build offers the download,
        // so the notice sends the person there instead of opening a screen
        // of its own.
        onOpen: () => _tabRequests.add(SakinaTab.settings),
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
    _taps?.cancel();
    _tabRequests.close();
    _heading.dispose();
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
                          packs: _packs,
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
                          headingListenable: _heading,
                          now: widget.now,
                          supportActions: widget.supportActions,
                          urlOpener:
                              widget.urlOpener ??
                              const PlatformUrlOpener().call,
                          versionName: widget.versionName,
                          versionCode: widget.versionCode,
                          adhanController: _adhan,
                          position: _position,
                          lastPositionStore: widget.lastPositionStore,
                          savedAyahStore: widget.savedAyahStore,
                          adhkarScreen: adhkar.AdhkarScreen(
                            repository: _adhkarRepository,
                            progressStore: _adhkarProgress,
                            arabicDigits: settings.arabicDigits,
                          ),
                          heartScreen: heart.HeartDailyScreen(
                            mirrorStore: _mirrorStore,
                            compassStore: _compassStore,
                            arabicDigits: settings.arabicDigits,
                          ),
                          fastingScreen: fasting.FastingScreen(
                            store: _fastingPreferences,
                            now: _heartClock,
                            arabicDigits: settings.arabicDigits,
                            hijriAdjustmentDays: settings.hijriAdjustmentDays,
                            onPreferencesChanged: _onFastingPreferencesChanged,
                          ),
                          zakatScreen: zakat.ZakatScreen(
                            arabicDigits: settings.arabicDigits,
                          ),
                          asmaScreen: asma.AsmaScreen(
                            arabicDigits: settings.arabicDigits,
                          ),
                          updateChecker: widget.updateChecker,
                          updateNotifier: widget.updateNotifier,
                          updateInstaller: widget.updateInstaller,
                          adhkarReminders: _adhkarReminders,
                          tabRequests: _tabRequests.stream,
                          onSettingsChanged: _update,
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
    this.packs,
    required this.compassStatus,
    required this.headingDegrees,
    this.headingListenable,
    required this.onSettingsChanged,
    required this.supportActions,
    required this.urlOpener,
    required this.versionName,
    required this.versionCode,
    required this.adhanController,
    required this.adhkarScreen,
    required this.heartScreen,
    required this.fastingScreen,
    required this.zakatScreen,
    required this.asmaScreen,
    required this.updateChecker,
    required this.updateNotifier,
    required this.adhkarReminders,
    required this.tabRequests,
    this.updateInstaller,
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

  /// The packs and the tafsir. Null leaves the library section out and the
  /// reader without a tafsir button.
  final PacksHost? packs;

  final BundledHadithLibrary hadithLibrary;
  final CompassStatus compassStatus;
  final double? headingDegrees;

  /// The live heading, so the qibla screen can follow the needle without the
  /// shell rebuilding for it.
  final ValueListenable<double?>? headingListenable;
  final DateTime Function()? now;

  /// One way in for every setting the screens change.
  final void Function(AppSettings settings) onSettingsChanged;

  final SupportActions supportActions;
  final UrlOpener urlOpener;
  final String versionName;

  /// The build's own version code: what the update check compares against.
  final int versionCode;

  /// The adhan switches and the schedule behind them.
  final adhan.AdhanController adhanController;

  /// The adhkar section, built by the app so the design system stays free
  /// of the corpus asset.
  final Widget adhkarScreen;

  /// The heart section, built by the app so the design system stays free of
  /// the feature's records.
  final Widget heartScreen;

  /// The three screens that are not sections in the bar: the fasting
  /// section, the zakat calculator and the names of Allah. Home opens them
  /// on the navigator.
  final Widget fastingScreen;
  final Widget zakatScreen;
  final Widget asmaScreen;

  /// Says once per version that the download is done: the notification that
  /// also draws the dot on the app's own icon.
  final UpdateNotifier updateNotifier;

  /// The update check the settings row runs when the user asks for it.
  final UpdateChecker updateChecker;

  /// The in-app download and install behind the update row. Null on a
  /// build that cannot install one, and the row opens the link instead.
  final UpdateInstaller? updateInstaller;

  /// The two adhkar reminders, shared with the app so a tap on one opens
  /// this shell's adhkar section.
  final adhan.AdhkarReminderController adhkarReminders;

  /// Sections the app asks the shell to open (a tapped reminder).
  final Stream<SakinaTab> tabRequests;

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

  /// The update row's state machine. It checks nothing until the row's
  /// button is tapped.
  late final UpdateController _update = UpdateController(
    checker: widget.updateChecker,
    installer: widget.updateInstaller ?? const UnsupportedUpdateInstaller(),
    currentVersion: widget.versionName,
    currentVersionCode: widget.versionCode,
    platform: _platform,
    openUrl: widget.urlOpener,
  );

  /// The misbaha's counter, kept in the same preferences the adhkar counter
  /// uses.
  final _tasbih = adhkar.TasbihStore(
    store: adhkar.SharedPreferencesKeyValueStore(),
  );

  UpdatePlatform get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => UpdatePlatform.ios,
    TargetPlatform.android => UpdatePlatform.android,
    _ => UpdatePlatform.web,
  };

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
    WidgetsBinding.instance.addObserver(this);
    widget.adhkarReminders.addListener(_onRemindersChanged);
    _update.addListener(_onUpdateChanged);
    unawaited(_refreshPermissionState());
    // The app looks for a newer build by itself: the check is cheap, and the
    // download follows without a tap. Nothing else leaves the phone.
    unawaited(_update.check());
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

  void _onRemindersChanged() {
    if (mounted) setState(() {});
  }

  void _onUpdateChanged() {
    if (!mounted) return;
    setState(() {});
    final info = _update.info;
    final code = info?.latestVersionCode;
    // One notice per version: the notifier remembers the last one it showed,
    // so a restart or a second progress event does not ring it again.
    if (_update.phase == UpdatePhase.ready &&
        code != null &&
        code != _notifiedUpdateCode) {
      _notifiedUpdateCode = code;
      unawaited(
        widget.updateNotifier.downloaded(
          version: info?.latestVersion ?? '',
          versionCode: code,
        ),
      );
    }
  }

  /// The version code the notice was already raised for in this run.
  int? _notifiedUpdateCode;

  void _onAdhanChanged() {
    if (mounted) setState(() {});
    unawaited(_refreshPermissionState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.adhanController.removeListener(_onAdhanChanged);
    widget.adhkarReminders.removeListener(_onRemindersChanged);
    _update.removeListener(_onUpdateChanged);
    _update.dispose();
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
        onMakeDefault: (editionId) =>
            unawaited(packs.setDefaultEdition(editionId)),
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
      for (final edition in library.editions) _creditFor(edition),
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
      updateAvailable: _update.hasUpdate,
      headingListenable: widget.headingListenable,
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
      tabRequests: widget.tabRequests,
      quranScreen: QuranHost(
        savedStore: widget.savedAyahStore,
        lastPage: _position.quranPage,
        onPageChanged: (page, surah) => _remember(page: page, surah: surah),
        onTafsir: widget.packs == null ? null : _openTafsir,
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
      heartScreen: widget.heartScreen,
      fastingScreen: widget.fastingScreen,
      zakatScreen: widget.zakatScreen,
      asmaScreen: widget.asmaScreen,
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
        notificationsAllowed: _notificationsAllowed,
        exactAlarmsAllowed: _exactAlarmsAllowed,
        adhanSounds: _adhanSoundChoices(),
        adhanSoundId: widget.adhanController.preferences.sound.id,
        adhanDurations: _adhanDurationChoices(),
        adhanDurationId: widget.adhanController.preferences.duration.id,
        downloadNote: _downloadNote,
        customSoundLabel: widget.adhanController.customSoundLabel,
        importError: widget.adhanController.importError,
        adhkarReminders: _reminderRows(format),
        onOpenTasbih: _openTasbih,
        update: _update.buildRow(arabicDigits: settings.arabicDigits),
      ),
      onAdhanToggle: _toggleAdhan,
      onAdhanSound: _setAdhanSound,
      onAdhanDuration: _setAdhanDuration,
      onOpenAdhanSound: _openAdhanSound,
      onPreviewAdhanSound: _previewAdhanSound,
      onRecordAdhan: _openRecorder,
      onImportAdhan: _importAdhan,
      onTestAdhan: _testAdhan,
      onOpenNotificationSettings: _openNotificationSettings,
      onOpenBatterySettings: _openBatterySettings,
      onRequestExactAlarms: _requestExactAlarms,
      onSettingsFieldTap: _openChoice,
      onOpenSupport: _openSupport,
      onOpenTasbih: _openTasbih,
      onOpenBixel: () => _openLink(kBixelUrl),
      onOpenFacebook: () => _openLink(kBixelFacebookUrl),
      onOpenPrivacy: () => _openLink(kPrivacyUrl),
      onOpenTerms: () => _openLink(kTermsUrl),
      onContactDeveloper: () =>
          _openContact(title: 'تواصل مع المطور', subject: kContactSubject),
      onContribute: () =>
          _openContact(title: 'ساهم في سكينة', subject: kContributeSubject),
    );
  }

  /// The two reminder rows: their switch, and the time they fire at, in the
  /// same clock format as the prayer times above them.
  List<AdhkarReminderRow> _reminderRows(DisplayFormat format) {
    final city = cityForSettings(widget.settings);
    return [
      for (final kind in adhan.AdhkarReminderKind.values)
        () {
          final setting = widget.adhkarReminders.preferences.forKind(kind);
          final minutes = widget.adhkarReminders.minutesToday(
            kind,
            city: city,
            configKey: widget.settings.configKey,
          );
          final time = minutes == null ? null : format.clock(minutes);
          final label = setting.customMinutes == null
              ? kind.defaultLabelAr
              : 'في وقت ثابت';
          return AdhkarReminderRow(
            title: kind.labelAr,
            on: setting.enabled,
            timeLabel: [
              label,
              ?time,
              if (!setting.enabled) 'مقفول',
            ].join(' · '),
            onToggle: (on) => unawaited(_toggleReminder(kind, on)),
            onTime: () => unawaited(_pickReminderTime(kind)),
          );
        }(),
    ];
  }

  /// Switches one reminder on or off. Turning it on is when the app asks
  /// for notification permission, the same way a prayer switch does.
  Future<void> _toggleReminder(adhan.AdhkarReminderKind kind, bool on) async {
    await widget.adhkarReminders.setEnabled(
      kind,
      on,
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    await _refreshPermissionState();
  }

  /// Picks the reminder's time, or goes back to following the prayer.
  ///
  /// The dialog always offers «بعد الصلاة بساعة» as a way back: a custom
  /// time that a person cannot undo is a setting they are stuck with.
  Future<void> _pickReminderTime(adhan.AdhkarReminderKind kind) async {
    final setting = widget.adhkarReminders.preferences.forKind(kind);
    final current = widget.adhkarReminders.minutesToday(
      kind,
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: (current ?? 6 * 60) ~/ 60,
        minute: (current ?? 6 * 60) % 60,
      ),
      helpText: 'وقت ${kind.labelAr}',
    );
    if (!mounted) return;
    if (picked == null) return;
    await widget.adhkarReminders.setTime(
      kind,
      picked.hour * 60 + picked.minute,
      city: cityForSettings(widget.settings),
      configKey: widget.settings.configKey,
    );
    if (!mounted) return;
    if (setting.customMinutes == null) {
      // Nothing to undo yet; the picked time is now the reminder's time.
      return;
    }
  }

  /// Opens the misbaha.
  Future<void> _openTasbih() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => adhkar.TasbihScreen(
          store: _tasbih,
          arabicDigits: widget.settings.arabicDigits,
        ),
      ),
    );
  }

  /// One line under the notification switches, for a state the user has to
  /// know about. Null when there is nothing to say.
  String? get _adhanNote {
    final failure = widget.adhanController.lastError;
    if (failure != null) {
      // The raw reason in brackets: the person can send it, and a schedule
      // that was never built stops being a silent one.
      final detail = failure.length > 140
          ? '${failure.substring(0, 140)}…'
          : failure;
      return 'مش قادر أجدول التنبيه على الموبايل ده. اختياراتك محفوظة. '
          '($detail)';
    }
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
      // Switched on and allowed, but the alert will be an inexact alarm:
      // Android 14+ refuses exact alarms to a new install until the person
      // allows them, and Doze can hold an inexact one for hours.
      if (on && result.didWork && !result.exact) {
        await _askForExactAlarmsOnce();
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
    // Switches on and the phone refusing: say it at the top of the app, not
    // only in a settings row the person has no reason to scroll to. Once
    // per launch, and only when a prayer is switched on.
    if (widget.adhanController.preferences.anyEnabled) {
      _warnAboutAdhanPermissions();
    }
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

  /// The permission line is raised once per launch, not on every rebuild.
  bool _warnedPermissions = false;

  /// Android's exact-alarm screen is opened once per launch, the first time
  /// a prayer is switched on. The settings row asks again on demand.
  bool _askedExactAlarms = false;

  Future<void> _askForExactAlarmsOnce() async {
    if (_askedExactAlarms) return;
    _askedExactAlarms = true;
    await widget.adhanController.requestExactAlarms();
    await _refreshPermissionState();
  }

  /// One line at app start when the phone will not let the alert work: the
  /// switches look on and nothing rings, and a person should not find that
  /// out at Fajr. Once per launch, and only when a prayer is switched on.
  void _warnAboutAdhanPermissions() {
    if (_warnedPermissions) return;
    final blocked = _notificationsAllowed == false;
    final inexact = _exactAlarmsAllowed == false;
    if (!blocked && !inexact) return;
    _warnedPermissions = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          blocked
              ? 'الإشعارات مقفولة من إعدادات النظام، فتنبيه الأذان مش هيوصل'
              : 'المنبه الدقيق مش مسموح، فتنبيه الأذان ممكن يتأخر أو ميجيش',
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'افتح',
          onPressed: () => unawaited(
            blocked ? _openNotificationSettings() : _askForExactAlarmsOnce(),
          ),
        ),
      ),
    );
  }

  Future<void> _openChoice(SettingsField field) async {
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

  static String _fieldTitle(SettingsField field) => switch (field) {
    SettingsField.city => 'اختيار المدينة',
    SettingsField.method => 'طريقة الحساب',
    SettingsField.madhab => 'المذهب (العصر)',
    SettingsField.theme => 'المظهر',
    SettingsField.textSize => 'حجم الخط',
    SettingsField.hijriAdjustment => 'التاريخ الهجري',
  };

  static String _selectedId(SettingsField field, AppSettings settings) =>
      switch (field) {
        SettingsField.city => settings.cityId,
        SettingsField.method => settings.configKey,
        SettingsField.madhab => settings.madhab.name,
        SettingsField.theme => settings.theme.name,
        SettingsField.textSize => settings.textSize.name,
        SettingsField.hijriAdjustment => '${settings.hijriAdjustmentDays}',
      };

  /// A mail to the developer, with the subject the row promises, so a
  /// message about a recitation and a message about a bug do not land in
  /// the same thread.
  String _mailto(String subject) =>
      'mailto:$kSupportEmail?subject=${Uri.encodeComponent(subject)}';

  /// The sounds this build can play. «تسجيلي» appears only once the person
  /// has a recording: a choice that cannot work is worse than no choice.
  List<SakinaChoice> _adhanSoundChoices() => [
    for (final sound in adhan.AdhanSound.values)
      if (sound != adhan.AdhanSound.custom ||
          widget.adhanController.preferences.customRecordingId != null)
        SakinaChoice(
          id: sound.id,
          label: sound.labelAr,
          note: sound.noteAr,
          group: sound.groupAr,
        ),
  ];

  List<SakinaChoice> _adhanDurationChoices() => [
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
  ];

  /// Opens «صوت الأذان» on a screen of its own: the list of sounds, the
  /// duration, the recorder and the import, instead of all of it sitting in
  /// the settings page.
  void _openAdhanSound() {
    final preferences = widget.adhanController.preferences;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaAdhanSoundScreen(
          sounds: _adhanSoundChoices(),
          soundId: preferences.sound.id,
          durations: _adhanDurationChoices(),
          durationId: preferences.duration.id,
          downloadNote: _downloadNote,
          customSoundLabel: widget.adhanController.customSoundLabel,
          importError: widget.adhanController.importError,
          onSound: _setAdhanSound,
          onPreviewSound: _previewAdhanSound,
          onDuration: _setAdhanDuration,
          onRecord: _openRecorder,
          onImport: _importAdhan,
        ),
      ),
    );
  }

  /// Opens the address screen: the email in text, a copy button that works
  /// with no mail app installed, and the mail app as one option.
  void _openContact({required String title, required String subject}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaContactScreen(
          title: title,
          email: kSupportEmail,
          subject: subject,
          onOpenMail: () => _openLink(_mailto(subject)),
        ),
      ),
    );
  }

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
