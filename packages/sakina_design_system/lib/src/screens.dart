import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_qibla_compass/qibla_compass.dart';

import 'components.dart';
import 'tokens.dart';

/// Data the screens need. Prayer/qibla values are real, computed by
/// prayer_logic through the prayer_wiring controller and passed in by
/// the app composition root; [SakinaSampleData] remains only for the
/// not-yet-wired screens (Quran index, adhkar, settings) and is always
/// badged there.
class PrayerEntry {
  const PrayerEntry(this.name, this.time, {this.isNext = false});
  final String name;
  final String time;
  final bool isNext;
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
  Widget build(BuildContext context) => Scaffold(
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
                  Expanded(child: Text('سَكينة', style: SakinaType.display)),
                ],
              ),
              const SizedBox(height: SakinaSpacing.xs),
              Text(
                '$cityName • $hijriLabel',
                style: SakinaType.body.copyWith(color: SakinaColors.muted),
              ),
              const SizedBox(height: SakinaSpacing.lg),
              Container(
                padding: const EdgeInsets.all(SakinaSpacing.lg),
                decoration: BoxDecoration(
                  color: SakinaColors.deepGreen,
                  borderRadius: BorderRadius.circular(SakinaRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الصلاة القادمة',
                      style:
                          SakinaType.caption.copyWith(color: SakinaColors.mint),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            nextPrayer,
                            style: SakinaType.display.copyWith(
                              color: SakinaColors.sand,
                            ),
                          ),
                        ),
                        Text(
                          nextPrayerTime,
                          style: SakinaType.clock.copyWith(
                            color: SakinaColors.gold,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      'موعد الأذان محسوب محليًا على الجهاز',
                      style:
                          SakinaType.caption.copyWith(color: SakinaColors.mint),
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
                      PrayerRow(name: p.name, time: p.time, isNext: p.isNext),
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
                      style: SakinaType.caption
                          .copyWith(color: SakinaColors.muted),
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
/// ([CompassStatus.unavailable]) the dial stays north-up and the screen
/// says so: the bearing is still correct, the needle is just not live.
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
        CompassStatus.waiting => 'بنستنى قراءة حساس البوصلة…',
        CompassStatus.unavailable =>
          'مفيش حساس بوصلة متاح على الجهاز، فالسهم مش متحرك. '
              'الزاوية فوق محسوبة صح من الشمال الحقيقي — '
              'استخدم بوصلة خارجية أو اعرف اتجاه الشمال.',
      };

  @override
  Widget build(BuildContext context) {
    final heading = compassStatus == CompassStatus.unavailable ||
            compassStatus == CompassStatus.waiting
        ? null
        : headingDegrees;
    final needle = heading == null
        ? qiblaBearingDegrees
        : needleRotationDegrees(
            qiblaBearingDegrees: qiblaBearingDegrees,
            headingDegrees: heading,
          );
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
                style: SakinaType.body.copyWith(color: SakinaColors.muted),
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
    required this.needleDegrees,
    required this.dialRotationDegrees,
    required this.live,
  });
  final double needleDegrees;
  final double dialRotationDegrees;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = SakinaColors.card);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = SakinaColors.line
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
          ..color = long ? SakinaColors.green : SakinaColors.line
          ..strokeWidth = long ? 3 : 1.5,
      );
    }
    // North marker on the dial.
    final north = dial;
    final northTip = c + Offset(math.sin(north), -math.cos(north)) * (r - 26);
    canvas.drawCircle(northTip, 7, Paint()..color = SakinaColors.green);

    final a = needleDegrees * math.pi / 180;
    final tip = c + Offset(math.sin(a), -math.cos(a)) * (r - 34);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = live ? SakinaColors.gold : SakinaColors.muted
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 10, Paint()..color = SakinaColors.deepGreen);
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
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
                  const Icon(Icons.favorite_outline, color: SakinaColors.green),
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
            style: SakinaType.caption.copyWith(color: SakinaColors.muted),
          ),
        ],
      );
}

/// Settings: the two rows that work in this build (city, clock format)
/// and the ones that do not exist yet, each marked "قريبًا" instead of
/// pretending to be a working control.
class SakinaSettingsScreen extends StatelessWidget {
  const SakinaSettingsScreen({
    super.key,
    required this.cityName,
    required this.use24Hour,
    this.arabicDigits = true,
    this.onCityTap,
    this.onClockToggle,
    this.onDigitsToggle,
    this.onNotReady,
  });
  final String cityName;
  final bool use24Hour;
  final bool arabicDigits;
  final VoidCallback? onCityTap;
  final VoidCallback? onClockToggle;
  final VoidCallback? onDigitsToggle;
  final void Function(String label)? onNotReady;

  @override
  Widget build(BuildContext context) => _Page(
        title: 'الإعدادات',
        showSampleBadge: false,
        children: [
          SakinaCard(
            padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
            child: Column(
              children: [
                _row(
                  Icons.location_on_outlined,
                  'المدينة',
                  cityName,
                  onTap: onCityTap,
                ),
                _row(
                  Icons.schedule_outlined,
                  'صيغة الوقت',
                  use24Hour ? '٢٤ ساعة' : '١٢ ساعة (ص/م)',
                  onTap: onClockToggle,
                ),
                _row(
                  Icons.pin_outlined,
                  'الأرقام',
                  arabicDigits ? 'عربي ٠١٢٣' : 'لاتيني 0123',
                  onTap: onDigitsToggle,
                ),
                _row(
                  Icons.calculate_outlined,
                  'طريقة الحساب',
                  'الهيئة المصرية العامة للمساحة',
                  onTap: onNotReady == null
                      ? null
                      : () => onNotReady!('طريقة الحساب'),
                ),
                _row(
                  Icons.balance_outlined,
                  'المذهب (العصر)',
                  'الجمهور',
                  onTap: onNotReady == null
                      ? null
                      : () => onNotReady!('المذهب (العصر)'),
                ),
                _row(
                  Icons.notifications_outlined,
                  'تنبيه الأذان',
                  'مش مفعّل',
                  onTap: onNotReady == null
                      ? null
                      : () => onNotReady!('تنبيه الأذان'),
                ),
                _row(
                  Icons.dark_mode_outlined,
                  'المظهر',
                  'حسب النظام',
                  onTap:
                      onNotReady == null ? null : () => onNotReady!('المظهر'),
                ),
              ],
            ),
          ),
          const SizedBox(height: SakinaSpacing.md),
          const SakinaCard(
            child: Text(
              'تطبيق مجاني بالكامل، بدون إعلانات، وبدون جمع بيانات أو إرسالها لخوادم.',
              style: SakinaType.body,
            ),
          ),
        ],
      );

  Widget _row(
    IconData icon,
    String title,
    String value, {
    VoidCallback? onTap,
  }) =>
      ListTile(
        minTileHeight: SakinaSpacing.minTouch,
        leading: Icon(icon, color: SakinaColors.green),
        title: Text(
          title,
          style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          value,
          style: SakinaType.caption.copyWith(color: SakinaColors.muted),
        ),
        trailing: onTap == null
            ? const NotReadyBadge()
            : const Icon(Icons.chevron_left, color: SakinaColors.muted),
        onTap: onTap,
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
                      return ListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        leading: Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: selected
                              ? SakinaColors.green
                              : SakinaColors.muted,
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
                          style: SakinaType.caption
                              .copyWith(color: SakinaColors.muted),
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
    this.onCitySelected,
    this.onClockFormatChanged,
    this.onDigitsChanged,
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
  final void Function(String cityId)? onCitySelected;
  final void Function(bool use24Hour)? onClockFormatChanged;
  final bool arabicDigits;
  final void Function(bool arabicDigits)? onDigitsChanged;
  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell> {
  int _index = 0;

  /// The Quran section is built on first visit, not at app start: its text
  /// asset is 1.6 MB and nobody needs it parsed while looking at prayer
  /// times. Until then the tab holds an empty box.
  bool _quranVisited = false;

  void _select(int i) => setState(() {
        _index = i;
        if (i == 1) _quranVisited = true;
      });

  void _notReady(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label — لسه مش جاهز في النسخة دي')),
    );
  }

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
    final pages = <Widget>[
      SakinaHomeScreen(
        prayers: widget.prayers,
        nextPrayer: widget.nextPrayer,
        nextPrayerTime: widget.nextPrayerTime,
        cityName: widget.cityName,
        hijriLabel: widget.hijriLabel,
        onShortcut: _select,
      ),
      _quranVisited
          ? (widget.quranScreen ?? const SakinaQuranScreen())
          : const SizedBox.shrink(),
      SakinaQiblaScreen(
        qiblaBearingDegrees: widget.qiblaBearingDegrees,
        compassStatus: widget.compassStatus,
        headingDegrees: widget.headingDegrees,
        arabicDigits: widget.arabicDigits,
      ),
      const SakinaAdhkarScreen(),
      SakinaSettingsScreen(
        cityName: widget.cityName,
        use24Hour: widget.clockUse24Hour,
        arabicDigits: widget.arabicDigits,
        onCityTap: widget.onCitySelected == null ? null : _pickCity,
        onClockToggle: widget.onClockFormatChanged == null
            ? null
            : () => widget.onClockFormatChanged!(!widget.clockUse24Hour),
        onDigitsToggle: widget.onDigitsChanged == null
            ? null
            : () => widget.onDigitsChanged!(!widget.arabicDigits),
        onNotReady: _notReady,
      ),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              label: 'القرآن',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              label: 'القبلة',
            ),
            NavigationDestination(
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
                    icon: const Icon(Icons.close, color: SakinaColors.muted),
                  ),
                ],
              ),
              const SizedBox(height: SakinaSpacing.md),
              Container(
                padding: const EdgeInsets.all(SakinaSpacing.lg),
                decoration: BoxDecoration(
                  color: SakinaColors.deepGreen,
                  borderRadius: BorderRadius.circular(SakinaRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فيه نسخة أحدث من سَكينة',
                      style: SakinaType.caption.copyWith(
                        color: SakinaColors.mint,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            latestVersion,
                            style: SakinaType.display.copyWith(
                              color: SakinaColors.sand,
                            ),
                          ),
                        ),
                        Text(
                          'عندك $currentVersion',
                          style: SakinaType.caption.copyWith(
                            color: SakinaColors.mint,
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
                      color: SakinaColors.danger,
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
              const SakinaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '١. اضغط «افتح لينك التحميل» — بيفتح صفحة تنزيل '
                      'الـAPK في المتصفح.',
                      style: SakinaType.body,
                    ),
                    SizedBox(height: SakinaSpacing.sm),
                    Text(
                      '٢. نزّل الملف وافتحه. أول مرة، أندرويد هيسألك تسمح '
                      'للمصدر ده إنه يثبّت تطبيقات.',
                      style: SakinaType.body,
                    ),
                    SizedBox(height: SakinaSpacing.sm),
                    Text(
                      '٣. ثبّت عادي — مدينتك وإعداداتك بتفضل زي ما هي.',
                      style: SakinaType.body,
                    ),
                    SizedBox(height: SakinaSpacing.md),
                    Text(
                      'ده مش تحديث من متجر Play: التطبيق مش بينزّل ولا '
                      'بيثبّت حاجة لوحده، وإنت اللي بتنزّل وبتثبّت.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: SakinaColors.muted,
                      ),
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
