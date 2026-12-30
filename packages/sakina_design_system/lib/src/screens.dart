import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';

import 'app_name.dart';
import 'components.dart';
import 'settings_screens.dart';
import 'tokens.dart';

/// Data the screens need. Prayer/qibla values are real, computed by
/// prayer_logic through the prayer_wiring controller and passed in by
/// the app composition root; [SakinaSampleData] remains only for the
/// not-yet-wired screens (Quran index, adhkar, settings) and is always
/// badged there.
class PrayerEntry {
  const PrayerEntry(
    this.name,
    this.time, {
    this.isNext = false,
    this.notify = false,
    this.onBellTap,
    this.bellTooltip = 'تنبيه الأذان',
  });
  final String name;
  final String time;
  final bool isNext;

  /// Whether this prayer's adhan notification is on.
  final bool notify;

  /// Null for a row that cannot notify (sunrise is not a prayer).
  final VoidCallback? onBellTap;

  final String bellTooltip;
}

/// One selectable city in the picker. The design system does not depend
/// on the prayer package: the app maps its `City` records onto this.
class CityOption {
  const CityOption({
    required this.id,
    required this.nameAr,
    required this.governorateAr,
  });
  final String id;
  final String nameAr;
  final String governorateAr;
}

abstract final class SakinaSampleData {
  static const city = 'القاهرة';
  static const surahs = <(String, String)>[
    ('الفاتحة', '٧ آيات'),
    ('البقرة', '٢٨٦ آية'),
    ('آل عمران', '٢٠٠ آية'),
    ('الكهف', '١١٠ آيات'),
    ('يس', '٨٣ آية'),
    ('الملك', '٣٠ آية'),
  ];
  static const adhkarCategories = <String>[
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار بعد الصلاة',
    'أذكار النوم',
  ];
}

class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.children,
    this.showSampleBadge = true,
  });
  final bool showSampleBadge;
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.lg,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: SakinaType.title)),
                  if (showSampleBadge) const SampleBadge(),
                ],
              ),
              const SizedBox(height: SakinaSpacing.lg),
              ...children,
            ],
          ),
        ),
      );
}

/// Home: next prayer hero + today's times + shortcuts. RTL-first.
/// [prayers] and [nextPrayer] are computed values from the
/// prayer_wiring controller (prayer_logic), never sample data.
class SakinaHomeScreen extends StatelessWidget {
  const SakinaHomeScreen({
    super.key,
    required this.prayers,
    required this.nextPrayer,
    required this.nextPrayerTime,
    required this.cityName,
    required this.hijriLabel,
    this.onShortcut,
  });
  final List<PrayerEntry> prayers;
  final String nextPrayer;
  final String nextPrayerTime;
  final String cityName;
  final String hijriLabel;
  final void Function(int index)? onShortcut;
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.lg,
            SakinaSpacing.page,
            // Extra room under the shortcuts row: it sits right above the
            // bottom navigation bar and reads crowded at the base padding.
            SakinaSpacing.xl + SakinaSpacing.md,
          ),
          children: [
            const Row(
              children: [
                Expanded(child: Text(kAppNameAr, style: SakinaType.display)),
              ],
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              '$cityName • $hijriLabel',
              style: SakinaType.body.copyWith(color: palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            Container(
              padding: const EdgeInsets.all(SakinaSpacing.lg),
              decoration: BoxDecoration(
                color: palette.deepGreen,
                borderRadius: BorderRadius.circular(SakinaRadius.lg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الصلاة القادمة',
                    style: SakinaType.caption.copyWith(color: palette.mint),
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nextPrayer,
                          style: SakinaType.display.copyWith(
                            color: palette.onDeepGreen,
                          ),
                        ),
                      ),
                      Text(
                        nextPrayerTime,
                        style: SakinaType.clock.copyWith(
                          color: palette.gold,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: SakinaSpacing.sm),
                  Text(
                    'موعد الأذان محسوب محليًا على الجهاز',
                    style: SakinaType.caption.copyWith(color: palette.mint),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('مواقيت اليوم'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
              child: Column(
                children: [
                  for (final p in prayers)
                    PrayerRow(
                      name: p.name,
                      time: p.time,
                      isNext: p.isNext,
                      bellOn: p.notify,
                      onBellTap: p.onBellTap,
                      bellTooltip: p.bellTooltip,
                    ),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.lg),
            const SectionTitle('اختصارات'),
            Row(
              children: [
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.menu_book_outlined,
                    label: 'القرآن',
                    onTap: () => onShortcut?.call(1),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.explore_outlined,
                    label: 'القبلة',
                    onTap: () => onShortcut?.call(2),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.favorite_outline,
                    label: 'الأذكار',
                    onTap: () => onShortcut?.call(3),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.settings_outlined,
                    label: 'الإعدادات',
                    onTap: () => onShortcut?.call(4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Quran index placeholder: names/counts only, NO scripture text until
/// licensed content is approved (RESEARCH gates).
class SakinaQuranScreen extends StatelessWidget {
  const SakinaQuranScreen({super.key});
  @override
  Widget build(BuildContext context) => _Page(
        title: 'القرآن الكريم',
        children: [
          const SakinaCard(
            child: Text(
              'نص المصحف يدخل بعد اعتماد حزمة المحتوى المرخّصة ومراجعتها. '
              'القائمة التالية أسماء وعدد آيات فقط كهيكل واجهة.',
              style: SakinaType.body,
            ),
          ),
          const SizedBox(height: SakinaSpacing.md),
          SakinaCard(
            padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
            child: Column(
              children: [
                for (final (name, count) in SakinaSampleData.surahs)
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    title: Text(
                      name,
                      style:
                          SakinaType.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                    trailing: Text(
                      count,
                      style: SakinaType.caption.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}

/// Qibla compass. [qiblaBearingDegrees] is computed by prayer_logic
/// (`qiblaBearingDegrees(lat, lng)`) for the current city.
///
/// With a heading from the device's magnetometer the needle follows the
/// qibla as the phone turns and the dial rotates with it. Without one
/// ([CompassStatus.unavailable]), or with one the compass reports as
/// [CompassStatus.unreliable], the dial stays north-up and the screen says
/// so: the bearing is still correct, the needle is just not live.
class SakinaQiblaScreen extends StatelessWidget {
  const SakinaQiblaScreen({
    super.key,
    required this.qiblaBearingDegrees,
    this.compassStatus = CompassStatus.unavailable,
    this.headingDegrees,
    this.arabicDigits = true,
  });
  final double qiblaBearingDegrees;
  final CompassStatus compassStatus;
  final double? headingDegrees;
  final bool arabicDigits;

  String get _bearingText {
    final degrees = qiblaBearingDegrees.toStringAsFixed(0);
    return 'زاوية القبلة من الشمال: ${arabicDigits ? _toArabicIndic(degrees) : degrees}°';
  }

  String get _statusText => switch (compassStatus) {
        CompassStatus.ready =>
          'البوصلة شغّالة. لفّ الموبايل ببطء حتى يطلع السهم الذهبي لفوق.',
        CompassStatus.calibrating =>
          'بنجهّز البوصلة… حرّك الموبايل شوية على شكل رقم ٨.',
        CompassStatus.unreliable =>
          'قراءة البوصلة مش موثوقة دلوقتي (تشويش أو حساس مش معاير)، '
              'فالسهم مش بيتحرك. ابعد عن أي معدن أو مغناطيس وحرّك الموبايل '
              'على شكل رقم ٨. الزاوية فوق محسوبة صح من الشمال الحقيقي.',
        CompassStatus.waiting => 'بنستنى قراءة حساس البوصلة…',
        CompassStatus.unavailable =>
          'مفيش حساس بوصلة متاح على الجهاز، فالسهم مش متحرك. '
              'الزاوية فوق محسوبة صح من الشمال الحقيقي — '
              'استخدم بوصلة خارجية أو اعرف اتجاه الشمال.',
      };

  @override
  Widget build(BuildContext context) {
    // The needle is drawn live only when the reading can be trusted. A
    // heading that is still settling, that no sensor produced, or that the
    // compass itself calls unreliable stays out of the dial: the bearing is
    // still correct, a needle following a bad reading is not.
    final heading = compassStatus == CompassStatus.ready ||
            compassStatus == CompassStatus.calibrating
        ? headingDegrees
        : null;
    final needle = heading == null
        ? qiblaBearingDegrees
        : needleRotationDegrees(
            qiblaBearingDegrees: qiblaBearingDegrees,
            headingDegrees: heading,
          );
    final palette = context.palette;
    return _Page(
      title: 'اتجاه القبلة',
      showSampleBadge: false,
      children: [
        Center(
          child: SizedBox(
            width: 280,
            height: 280,
            child: CustomPaint(
              painter: _CompassPainter(
                palette: palette,
                needleDegrees: needle,
                dialRotationDegrees: heading == null ? 0 : -heading,
                live: heading != null,
              ),
            ),
          ),
        ),
        const SizedBox(height: SakinaSpacing.lg),
        SakinaCard(
          child: Column(
            children: [
              Text(_bearingText, style: SakinaType.title),
              const SizedBox(height: SakinaSpacing.sm),
              Text(
                _statusText,
                textAlign: TextAlign.center,
                style: SakinaType.body.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _toArabicIndic(String value) => String.fromCharCodes(value.codeUnits.map(
      (c) => c >= 0x30 && c <= 0x39 ? c + 0x660 - 0x30 : c,
    ));

class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.palette,
    required this.needleDegrees,
    required this.dialRotationDegrees,
    required this.live,
  });
  final SakinaPalette palette;
  final double needleDegrees;
  final double dialRotationDegrees;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = palette.card);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = palette.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final dial = dialRotationDegrees * math.pi / 180;
    for (var i = 0; i < 72; i++) {
      final a = i * math.pi / 36 + dial;
      final long = i % 18 == 0;
      canvas.drawLine(
        c + Offset(math.sin(a), -math.cos(a)) * (r - (long ? 18 : 10)),
        c + Offset(math.sin(a), -math.cos(a)) * (r - 4),
        Paint()
          ..color = long ? palette.green : palette.line
          ..strokeWidth = long ? 3 : 1.5,
      );
    }
    // North marker on the dial.
    final north = dial;
    final northTip = c + Offset(math.sin(north), -math.cos(north)) * (r - 26);
    canvas.drawCircle(northTip, 7, Paint()..color = palette.green);

    final a = needleDegrees * math.pi / 180;
    final tip = c + Offset(math.sin(a), -math.cos(a)) * (r - 34);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = live ? palette.gold : palette.muted
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 10, Paint()..color = palette.deepGreen);
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.palette != palette ||
      old.needleDegrees != needleDegrees ||
      old.dialRotationDegrees != dialRotationDegrees ||
      old.live != live;
}

/// Adhkar categories placeholder: no dhikr text until licensed content.
class SakinaAdhkarScreen extends StatelessWidget {
  const SakinaAdhkarScreen({super.key});
  @override
  Widget build(BuildContext context) => _Page(
        title: 'الأذكار',
        children: [
          for (final cat in SakinaSampleData.adhkarCategories) ...[
            SakinaCard(
              child: Row(
                children: [
                  Icon(Icons.favorite_outline, color: context.palette.green),
                  const SizedBox(width: SakinaSpacing.md),
                  Expanded(child: Text(cat, style: SakinaType.section)),
                  const NotReadyBadge(),
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.sm),
          ],
          const SizedBox(height: SakinaSpacing.sm),
          Text(
            'نصوص الأذكار تدخل بعد اعتماد حزمة المحتوى المرخّصة.',
            style: SakinaType.caption.copyWith(color: context.palette.muted),
          ),
        ],
      );
}

/// City picker: the shipped Egypt pack, grouped by governorate in the
/// order the pack lists them. Selecting a city pops back with its id.
class SakinaCityPickerScreen extends StatelessWidget {
  const SakinaCityPickerScreen({
    super.key,
    required this.cities,
    required this.selectedCityId,
    required this.onSelect,
  });
  final List<CityOption> cities;
  final String selectedCityId;
  final void Function(String cityId) onSelect;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('اختيار المدينة')),
          body: SafeArea(
            child: cities.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(SakinaSpacing.page),
                    child: Text(
                      'مفيش مدن متاحة في النسخة دي.',
                      style: SakinaType.body,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      vertical: SakinaSpacing.sm,
                    ),
                    itemCount: cities.length,
                    itemBuilder: (context, index) {
                      final city = cities[index];
                      final selected = city.id == selectedCityId;
                      final palette = context.palette;
                      return ListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        leading: Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: selected ? palette.green : palette.muted,
                        ),
                        title: Text(
                          city.nameAr,
                          style: SakinaType.body.copyWith(
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          city.governorateAr,
                          style: SakinaType.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        onTap: () {
                          onSelect(city.id);
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
          ),
        ),
      );
}

/// Bottom navigation shell wiring the five screens (RTL order).
///
/// Home, qibla and settings take real values from the app; the Quran and
/// adhkar screens are still badged sample data. Anything without a
/// destination says "قريبًا" when tapped instead of doing nothing.
class SakinaShell extends StatefulWidget {
  const SakinaShell({
    super.key,
    required this.prayers,
    required this.nextPrayer,
    required this.nextPrayerTime,
    required this.cityName,
    required this.hijriLabel,
    required this.qiblaBearingDegrees,
    this.clockUse24Hour = false,
    this.arabicDigits = true,
    this.compassStatus = CompassStatus.unavailable,
    this.headingDegrees,
    this.cities = const <CityOption>[],
    this.selectedCityId = '',
    this.quranScreen,
    this.hadithScreen,
    this.adhkarScreen,
    this.onCitySelected,
    this.onClockFormatChanged,
    this.onDigitsChanged,
    this.settingsValues,
    this.onSettingsFieldTap,
    this.onAdhanToggle,
    this.onOpenSupport,
  });
  final List<PrayerEntry> prayers;
  final String nextPrayer;
  final String nextPrayerTime;
  final String cityName;
  final String hijriLabel;
  final double qiblaBearingDegrees;
  final bool clockUse24Hour;
  final CompassStatus compassStatus;
  final double? headingDegrees;
  final List<CityOption> cities;
  final String selectedCityId;

  /// The Quran section, supplied by the app so this package stays free of
  /// the mushaf assets. Null keeps the placeholder screen.
  final Widget? quranScreen;

  /// The hadith section, supplied by the app so this package stays free of
  /// the dataset and its rules. Null means the build has no hadith section
  /// and the navigation bar does not offer one.
  final Widget? hadithScreen;

  /// The adhkar section, supplied by the app so this package stays free of
  /// the corpus asset. Null keeps the placeholder screen.
  final Widget? adhkarScreen;
  final void Function(String cityId)? onCitySelected;
  final void Function(bool use24Hour)? onClockFormatChanged;
  final bool arabicDigits;
  final void Function(bool arabicDigits)? onDigitsChanged;

  /// Everything the settings tab shows. A caller that has no settings
  /// store (the web build) leaves it null and gets the rows it can
  /// honour, with the rest marked as not ready.
  final SettingsValues? settingsValues;

  final void Function(SettingsField field)? onSettingsFieldTap;
  final void Function(String prayerId, bool on)? onAdhanToggle;
  final VoidCallback? onOpenSupport;

  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell> {
  int _index = 0;

  /// The Quran section is built on first visit, not at app start: its text
  /// asset is 1.6 MB and nobody needs it parsed while looking at prayer
  /// times. Until then the tab holds an empty box.
  bool _quranVisited = false;

  /// The hadith section is built on first visit too: it reads its asset
  /// index and a book on demand, and nothing should be parsed before the
  /// reader asks for it.
  bool _hadithVisited = false;

  /// The adhkar section is built on first visit too: its corpus is a
  /// 184 KB asset, and nothing should be parsed while the user is looking
  /// at prayer times.
  bool _adhkarVisited = false;

  /// Where the adhkar tab sits: the hadith tab is optional and shifts
  /// everything after it.
  int get _adhkarIndex => widget.hadithScreen != null ? 4 : 3;

  void _select(int i) => setState(() {
        _index = i;
        if (i == 1) _quranVisited = true;
        if (widget.hadithScreen != null && i == 2) _hadithVisited = true;
        if (i == _adhkarIndex) _adhkarVisited = true;
      });

  /// Rows a build without a settings store can honour: the values it
  /// shows are its real defaults, and every row it cannot change says
  /// so instead of doing nothing.
  SettingsValues get _valuesWithoutStore => SettingsValues(
        cityName: widget.cityName,
        use24Hour: widget.clockUse24Hour,
        arabicDigits: widget.arabicDigits,
        methodLabel: 'الهيئة المصرية العامة للمساحة',
        madhabLabel: 'الجمهور (شافعي/مالكي/حنبلي)',
        themeLabel: 'حسب النظام',
        textSizeLabel: 'عادي',
        hijriLabel: 'بدون تعديل',
      );

  Future<void> _pickCity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SakinaCityPickerScreen(
          cities: widget.cities,
          selectedCityId: widget.selectedCityId,
          onSelect: (id) => widget.onCitySelected?.call(id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hadith = widget.hadithScreen;
    // The home shortcuts use the original five-screen numbering; when the
    // hadith section is present it sits at index 2 and everything after it
    // shifts by one.
    int pageFor(int shortcut) =>
        hadith != null && shortcut >= 2 ? shortcut + 1 : shortcut;
    final pages = <Widget>[
      SakinaHomeScreen(
        prayers: widget.prayers,
        nextPrayer: widget.nextPrayer,
        nextPrayerTime: widget.nextPrayerTime,
        cityName: widget.cityName,
        hijriLabel: widget.hijriLabel,
        onShortcut: (i) => _select(pageFor(i)),
      ),
      _quranVisited
          ? (widget.quranScreen ?? const SakinaQuranScreen())
          : const SizedBox.shrink(),
      if (hadith != null) _hadithVisited ? hadith : const SizedBox.shrink(),
      SakinaQiblaScreen(
        qiblaBearingDegrees: widget.qiblaBearingDegrees,
        compassStatus: widget.compassStatus,
        headingDegrees: widget.headingDegrees,
        arabicDigits: widget.arabicDigits,
      ),
      _adhkarVisited
          ? (widget.adhkarScreen ?? const SakinaAdhkarScreen())
          : const SizedBox.shrink(),
      SakinaSettingsScreen(
        values: widget.settingsValues ?? _valuesWithoutStore,
        onFieldTap: widget.onSettingsFieldTap == null
            ? null
            : (field) {
                if (field == SettingsField.city) {
                  if (widget.onCitySelected != null) _pickCity();
                  return;
                }
                widget.onSettingsFieldTap!(field);
              },
        onClockToggle: widget.onClockFormatChanged == null
            ? null
            : () => widget.onClockFormatChanged!(!widget.clockUse24Hour),
        onDigitsToggle: widget.onDigitsChanged == null
            ? null
            : () => widget.onDigitsChanged!(!widget.arabicDigits),
        onAdhanToggle: widget.onAdhanToggle,
        onOpenSupport: widget.onOpenSupport,
      ),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'الرئيسية',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              label: 'القرآن',
            ),
            if (hadith != null)
              const NavigationDestination(
                icon: Icon(Icons.auto_stories_outlined),
                label: 'الحديث',
              ),
            const NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              label: 'القبلة',
            ),
            const NavigationDestination(
              icon: Icon(Icons.favorite_outline),
              label: 'الأذكار',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }
}

/// The update surface: shown when the release manifest names a newer build
/// than the one running.
///
/// It offers the download link and nothing else. It never downloads, never
/// installs, and never blocks the app: it is dismissible and the screens
/// underneath keep working. The copy says out loud that installing is
/// manual and that this is not Play's in-app update flow, so nobody waits
/// for the app to install itself.
class SakinaUpdateScreen extends StatelessWidget {
  const SakinaUpdateScreen({
    super.key,
    required this.currentVersion,
    required this.latestVersion,
    this.changelog,
    this.updateRequired = false,
    this.onOpenDownload,
    this.onDismiss,
  });

  /// Version the running build reports, e.g. `1.0.0`.
  final String currentVersion;

  /// Version the manifest names, e.g. `1.1.0`.
  final String latestVersion;

  /// Short "what is new" text from the manifest, shown as written.
  final String? changelog;

  /// True when the running build is below the minimum supported version.
  /// The screen says so, and stays dismissible: a prayer app must not lock
  /// someone out of their prayer times.
  final bool updateRequired;

  final VoidCallback? onOpenDownload;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final notes = changelog?.trim();
    final palette = context.palette;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.lg,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('تحديث متاح', style: SakinaType.display),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: onDismiss,
                    icon: Icon(Icons.close, color: palette.muted),
                  ),
                ],
              ),
              const SizedBox(height: SakinaSpacing.md),
              Container(
                padding: const EdgeInsets.all(SakinaSpacing.lg),
                decoration: BoxDecoration(
                  color: palette.deepGreen,
                  borderRadius: BorderRadius.circular(SakinaRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فيه نسخة أحدث من \$kAppNameAr',
                      style: SakinaType.caption.copyWith(color: palette.mint),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            latestVersion,
                            style: SakinaType.display.copyWith(
                              color: palette.onDeepGreen,
                            ),
                          ),
                        ),
                        Text(
                          'عندك $currentVersion',
                          style: SakinaType.caption.copyWith(
                            color: palette.mint,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (updateRequired) ...[
                const SizedBox(height: SakinaSpacing.md),
                SakinaCard(
                  child: Text(
                    'النسخة اللي عندك بقت قديمة، وممكن حاجات فيها متشتغلش. '
                    'نزّل الجديدة عشان تكمل.',
                    style: SakinaType.body.copyWith(
                      color: palette.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('الجديد في النسخة دي'),
              SakinaCard(
                child: Text(
                  notes == null || notes.isEmpty
                      ? 'مفيش تفاصيل مكتوبة للنسخة دي.'
                      : notes,
                  style: SakinaType.body,
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('إزاي تحدّث'),
              SakinaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '١. اضغط «افتح لينك التحميل» — بيفتح صفحة تنزيل '
                      'الـAPK في المتصفح.',
                      style: SakinaType.body,
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      '٢. نزّل الملف وافتحه. أول مرة، أندرويد هيسألك تسمح '
                      'للمصدر ده إنه يثبّت تطبيقات.',
                      style: SakinaType.body,
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      '٣. ثبّت عادي — مدينتك وإعداداتك بتفضل زي ما هي.',
                      style: SakinaType.body,
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    Text(
                      'ده مش تحديث من متجر Play: التطبيق مش بينزّل ولا '
                      'بيثبّت حاجة لوحده، وإنت اللي بتنزّل وبتثبّت.',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              FilledButton.icon(
                onPressed: onOpenDownload,
                icon: const Icon(Icons.download_outlined),
                label: const Text('افتح لينك التحميل'),
              ),
              const SizedBox(height: SakinaSpacing.xs),
              TextButton(onPressed: onDismiss, child: const Text('مش دلوقتي')),
            ],
          ),
        ),
      ),
    );
  }
}
