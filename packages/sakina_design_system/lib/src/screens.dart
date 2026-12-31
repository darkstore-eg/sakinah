import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'dart:async';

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
    this.showHeart = false,
    this.onOpenTasbih,
    this.onShortcut,
    this.onOpenFasting,
    this.onOpenZakat,
    this.onOpenAsma,
  });
  final List<PrayerEntry> prayers;
  final String nextPrayer;
  final String nextPrayerTime;
  final String cityName;
  final String hijriLabel;

  /// Whether this build has the heart section. False leaves home exactly as
  /// it was, with no card pointing at a section the bar does not offer.
  final bool showHeart;

  /// Opens the misbaha. Null leaves the card out: a card that opens
  /// nothing is worse than no card.
  final VoidCallback? onOpenTasbih;

  /// A home shortcut. It names the section, not a position in the bar:
  /// the bar gains and loses optional sections, and a number written here
  /// would point at the wrong one the day a tab is added.
  final void Function(SakinaTab tab)? onShortcut;

  /// The three tools that are screens of their own rather than sections in
  /// the bar. Null leaves the shortcut out: a tile that opens a screen this
  /// build does not have is worse than no tile.
  final VoidCallback? onOpenFasting;
  final VoidCallback? onOpenZakat;
  final VoidCallback? onOpenAsma;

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
                    onTap: () => onShortcut?.call(SakinaTab.quran),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.explore_outlined,
                    label: 'القبلة',
                    onTap: () => onShortcut?.call(SakinaTab.qibla),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.favorite_outline,
                    label: 'الأذكار',
                    onTap: () => onShortcut?.call(SakinaTab.adhkar),
                  ),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: ShortcutTile(
                    icon: Icons.settings_outlined,
                    label: 'الإعدادات',
                    onTap: () => onShortcut?.call(SakinaTab.settings),
                  ),
                ),
              ],
            ),
            if (showHeart) ...[
              const SizedBox(height: SakinaSpacing.md),
              _WideShortcut(
                icon: Icons.self_improvement,
                title: 'مرآة القلب',
                subtitle: 'مراجعة هادية ليومك وعمل خير واحد',
                onTap: () => onShortcut?.call(SakinaTab.heart),
              ),
            ],
            if (onOpenTasbih case final open?) ...[
              const SizedBox(height: SakinaSpacing.md),
              _WideShortcut(
                icon: Icons.blur_circular,
                title: 'المسبحة',
                subtitle: 'عدّ التسبيح، والعدّ محفوظ على جهازك',
                onTap: open,
              ),
            ],
            if (onOpenFasting != null ||
                onOpenZakat != null ||
                onOpenAsma != null) ...[
              const SizedBox(height: SakinaSpacing.lg),
              const SectionTitle('أدوات'),
              Row(
                children: [
                  if (onOpenFasting != null)
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.nightlight_outlined,
                        label: 'الصيام',
                        onTap: onOpenFasting,
                      ),
                    ),
                  if (onOpenFasting != null && onOpenZakat != null)
                    const SizedBox(width: SakinaSpacing.sm),
                  if (onOpenZakat != null)
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.calculate_outlined,
                        label: 'الزكاة',
                        onTap: onOpenZakat,
                      ),
                    ),
                  if (onOpenZakat != null && onOpenAsma != null)
                    const SizedBox(width: SakinaSpacing.sm),
                  if (onOpenAsma != null)
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.auto_awesome_outlined,
                        label: 'الأسماء الحسنى',
                        onTap: onOpenAsma,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A daily habit one tap from home: the heart section, the misbaha.
///
/// It is a wide card rather than a fifth tile: the shortcuts row already
/// holds four targets, and a fifth would squeeze them. The daily check-in,
/// the day's deed and the count of tasbih are what a reader comes back to
/// every day, so home names them instead of burying them a tab deeper.
class _WideShortcut extends StatelessWidget {
  const _WideShortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SakinaCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SakinaRadius.md),
        child: Container(
          constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpacing.md,
            vertical: SakinaSpacing.md,
          ),
          child: Row(
            children: [
              Icon(icon, color: palette.green),
              const SizedBox(width: SakinaSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SakinaType.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, color: palette.muted),
            ],
          ),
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

/// The two angles the dial is drawn from, in degrees clockwise from up.
///
/// The card does not move: the degrees and the Kaaba sit at their true
/// angles, so north is always up. Only the needle moves, and it shows where
/// the phone is pointing. That is what makes the dial readable: the needle
/// reaches the Kaaba mark only when the phone really is facing it.
///
/// (Both moving together is the bug this replaced: the needle was drawn
/// relative to the phone and the card was turned by the same amount, so the
/// needle sat on the Kaaba whatever the phone did.)
({double kaaba, double? needle}) qiblaDialAngles({
  required double qiblaBearingDegrees,
  double? headingDegrees,
}) {
  double normalise(double degrees) => (degrees % 360 + 360) % 360;
  return (
    kaaba: normalise(qiblaBearingDegrees),
    needle: headingDegrees == null ? null : normalise(headingDegrees),
  );
}

/// Qibla compass. [qiblaBearingDegrees] is computed by prayer_logic
/// (`qiblaBearingDegrees(lat, lng)`) for the current city.
///
/// The dial is a compass card: degrees round the rim, the Kaaba drawn where
/// it really sits for this city with its bearing written next to it, and a
/// needle that turns with the phone. The person turns until the needle lies
/// on the Kaaba mark; when it does the needle turns green, the screen says
/// so, and the phone gives one short vibration.
///
/// The needle is live only while the reading can be trusted. With no sensor
/// ([CompassStatus.unavailable]), a reading that is still settling, or one
/// the compass calls [CompassStatus.unreliable], the dial stays north-up and
/// the screen says why: the bearing is still correct, the needle is not.
class SakinaQiblaScreen extends StatefulWidget {
  const SakinaQiblaScreen({
    super.key,
    required this.qiblaBearingDegrees,
    this.compassStatus = CompassStatus.unavailable,
    this.headingDegrees,
    this.headingListenable,
    this.arabicDigits = true,
    this.alignmentToleranceDegrees = 5,
  });

  final double qiblaBearingDegrees;
  final CompassStatus compassStatus;
  final double? headingDegrees;

  /// A heading the app can update without rebuilding the shell around this
  /// screen. The compass emits several times a second; rebuilt through here,
  /// only the needle repaints. [headingDegrees] stays the value at build
  /// time, which is what tests and screenshots drive.
  final ValueListenable<double?>? headingListenable;
  final bool arabicDigits;

  /// How close to the bearing counts as standing on the qibla, in degrees.
  final double alignmentToleranceDegrees;

  @override
  State<SakinaQiblaScreen> createState() => _SakinaQiblaScreenState();
}

class _SakinaQiblaScreenState extends State<SakinaQiblaScreen>
    with SingleTickerProviderStateMixin {
  /// How quickly the needle closes on its target, in seconds: a first-order
  /// chase, so it never restarts and never stalls. It turns a new reading
  /// every 66 ms into motion that runs continuously instead of a sequence of
  /// little animations, each of which had to start and finish.
  static const _chaseSeconds = 0.09;

  /// Fastest the needle may travel, in degrees per second. A real turn stays
  /// under it; a jump in the reading cannot throw the needle across the dial.
  static const _maxSpeedDegreesPerSecond = 300.0;

  /// A change smaller than this does not move the needle at all. On a 300 px
  /// dial half a degree is about a pixel at the tip: anything less can only
  /// look like a twitch.
  static const _minMoveDegrees = 0.5;

  /// Close enough to the target to let the ticker stop.
  static const _settleDegrees = 0.05;

  /// Once the needle is on the Kaaba mark it stays there until the reading
  /// leaves by this much, so a phone held still does not make it shiver
  /// around a mark it has already reached.
  static const _holdLeaveDegrees = 3.0;

  /// What is drawn, published on its own so the needle repaints without the
  /// screen around it rebuilding.
  final _drawn = ValueNotifier<double?>(null);

  /// Where the needle is heading. The ticker chases it; the readings only set
  /// it, which is what keeps the drawing off the sensor's schedule.
  double? _target;

  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  /// The qibla bearing the needle is pinned to, or null while it follows the
  /// phone.
  double? _held;

  /// Whether the last heading was on the qibla, for the one-off vibration.
  bool _wasAligned = false;

  /// The heading the needle may follow, or null when there is none worth
  /// following. The compass itself already refuses an untrustworthy reading;
  /// this is the screen refusing to draw one.
  double? get _liveHeading {
    final heading = widget.headingListenable?.value ?? widget.headingDegrees;
    return switch (widget.compassStatus) {
      CompassStatus.ready || CompassStatus.calibrating => heading,
      _ => null,
    };
  }

  bool get _aligned => _isOnQibla(_liveHeading);

  bool _isOnQibla(double? heading) =>
      heading != null &&
      isFacingQibla(
        qiblaBearingDegrees: widget.qiblaBearingDegrees,
        headingDegrees: heading,
        toleranceDegrees: widget.alignmentToleranceDegrees,
      );

  @override
  void initState() {
    super.initState();
    widget.headingListenable?.addListener(_onHeadingChanged);
    _applyHeading();
  }

  @override
  void didUpdateWidget(SakinaQiblaScreen old) {
    super.didUpdateWidget(old);
    if (old.headingListenable != widget.headingListenable) {
      old.headingListenable?.removeListener(_onHeadingChanged);
      widget.headingListenable?.addListener(_onHeadingChanged);
    }
    if (old.headingDegrees != widget.headingDegrees ||
        old.compassStatus != widget.compassStatus ||
        old.qiblaBearingDegrees != widget.qiblaBearingDegrees ||
        old.alignmentToleranceDegrees != widget.alignmentToleranceDegrees ||
        old.headingListenable != widget.headingListenable) {
      _applyHeading();
    }
  }

  @override
  void dispose() {
    widget.headingListenable?.removeListener(_onHeadingChanged);
    _ticker.dispose();
    _drawn.dispose();
    super.dispose();
  }

  void _onHeadingChanged() => _applyHeading();

  /// Turns the current heading into a needle position: pin it to the Kaaba
  /// mark once it is close enough, hold it there, and chase anything else.
  void _applyHeading() {
    final heading = _liveHeading;
    _setTarget(_targetFor(heading));
    final aligned = _isOnQibla(heading);
    if (aligned != _wasAligned) {
      // One short vibration as the needle lands on the qibla, not a buzz per
      // sample while it stays there.
      if (aligned) HapticFeedback.mediumImpact();
      _wasAligned = aligned;
      if (mounted) setState(() {});
    }
  }

  void _setTarget(double? target) {
    _target = target;
    if (target == null) {
      _ticker.stop();
      _drawn.value = null;
      return;
    }
    final current = _drawn.value;
    if (current == null) {
      // First reading: the needle appears where it belongs instead of
      // sweeping in from nowhere.
      _drawn.value = target;
      return;
    }
    if (shortestArcDegrees(from: current, to: target).abs() < _minMoveDegrees) {
      return;
    }
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  /// One frame of the chase. Everything here is arithmetic on two doubles:
  /// no sensor call, no layout, no work that can block the frame.
  void _onTick(Duration elapsed) {
    final dt =
        (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    final target = _target;
    final current = _drawn.value;
    if (target == null || current == null) {
      _ticker.stop();
      return;
    }
    if (dt <= 0) return;
    final delta = shortestArcDegrees(from: current, to: target);
    if (delta.abs() <= _settleDegrees) {
      _drawn.value = target;
      _ticker.stop();
      return;
    }
    final eased = delta * (1 - math.exp(-dt / _chaseSeconds));
    final limit = _maxSpeedDegreesPerSecond * dt;
    final step = eased.abs() > limit ? limit * delta.sign : eased;
    _drawn.value = _normaliseAngle(current + step);
  }

  double? _targetFor(double? heading) {
    if (heading == null) {
      _held = null;
      return null;
    }
    if (_isOnQibla(heading)) {
      // Land on the mark exactly rather than stopping a tolerance short of it,
      // then stay there.
      _held ??= _normaliseAngle(widget.qiblaBearingDegrees);
      return _held;
    }
    final held = _held;
    if (held != null) {
      final left = shortestArcDegrees(
        from: held,
        to: _normaliseAngle(heading),
      ).abs();
      if (left < _holdLeaveDegrees) return held;
      _held = null;
    }
    return _normaliseAngle(heading);
  }

  String get _bearingText {
    final degrees = widget.qiblaBearingDegrees.toStringAsFixed(0);
    final shown = widget.arabicDigits ? _toArabicIndic(degrees) : degrees;
    return 'زاوية القبلة من الشمال: $shown°';
  }

  String get _statusText => switch (widget.compassStatus) {
        CompassStatus.ready =>
          'لفّ الموبايل ببطء لحد ما السهم يقع على علامة الكعبة.',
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
    final size = MediaQuery.of(context).size;
    // The heading is the direction of the top of the phone. With the screen
    // in landscape that is the side of the phone, so a needle drawn against
    // the screen would be a quarter turn out. Rather than draw a confident
    // wrong needle, ask for portrait.
    final portrait = size.height >= size.width;
    final aligned = _aligned && portrait;
    final palette = context.palette;
    final String message;
    if (!portrait && _liveHeading != null) {
      message = 'لفّ الموبايل طولي عشان البوصلة تدق — '
          'الحساس بيتقاس على طول الموبايل.';
    } else if (aligned) {
      message = 'أنت على القبلة.';
    } else {
      message = _statusText;
    }
    return _Page(
      title: 'اتجاه القبلة',
      showSampleBadge: false,
      children: [
        Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: ValueListenableBuilder<double?>(
              valueListenable: _drawn,
              builder: (context, drawn, _) => CustomPaint(
                painter: _CompassPainter(
                  palette: palette,
                  angles: qiblaDialAngles(
                    qiblaBearingDegrees: widget.qiblaBearingDegrees,
                    headingDegrees: portrait ? drawn : null,
                  ),
                  aligned: aligned,
                  arabicDigits: widget.arabicDigits,
                  kaabaLabel:
                      '${widget.arabicDigits ? _toArabicIndic(widget.qiblaBearingDegrees.toStringAsFixed(0)) : widget.qiblaBearingDegrees.toStringAsFixed(0)}°',
                ),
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
                message,
                textAlign: TextAlign.center,
                style: aligned
                    ? SakinaType.title.copyWith(color: palette.green)
                    : SakinaType.body.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _toArabicIndic(String value) => String.fromCharCodes(
      value.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? c + 0x660 - 0x30 : c),
    );

/// Any angle as 0..360, so a needle angle and a bearing can be compared.
double _normaliseAngle(double degrees) => (degrees % 360 + 360) % 360;

class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.palette,
    required this.angles,
    required this.aligned,
    required this.arabicDigits,
    required this.kaabaLabel,
  });

  final SakinaPalette palette;

  /// Where the Kaaba sits on the dial, and where the phone points. Neither
  /// moves with the other; see [qiblaDialAngles].
  final ({double kaaba, double? needle}) angles;

  final bool aligned;
  final bool arabicDigits;
  final String kaabaLabel;

  double _rad(double degrees) => degrees * math.pi / 180;

  /// A direction in degrees clockwise from up, as a unit offset.
  Offset _unit(double radians) => Offset(math.sin(radians), -math.cos(radians));

  String _number(int degrees) =>
      arabicDigits ? _toArabicIndic('$degrees') : '$degrees';

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
    double size, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          // Same fallback the theme names, for the same reason: the dial's
          // numbers are painted with no family of their own, and a renderer
          // with only these faces would draw a box instead of a digit.
          fontFamilyFallback: const <String>['Roboto', 'RobotoLatin'],
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  /// The Kaaba: a dark cube with its gold band, drawn on the dial face.
  ///
  /// The face is [SakinaPalette.deepGreen] too, so a cube filled with it has
  /// no edge of its own: only the band and the outline show, and an 18 px
  /// square of band and outline reads as a solid gold blob. The face is
  /// [SakinaPalette.ink] instead, which is the near-black the Kaaba is, and
  /// it stands out from the dial.
  void _cube(Canvas canvas, Offset center, double half) {
    final rect = Rect.fromCenter(
      center: center,
      width: half * 2,
      height: half * 2,
    );
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(2));
    canvas.drawRRect(shape, Paint()..color = palette.ink);
    canvas.drawRect(
      Rect.fromLTWH(
        rect.left,
        rect.top + rect.height * 0.30,
        rect.width,
        rect.height * 0.18,
      ),
      Paint()..color = palette.gold,
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = palette.gold,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // Arrival: a soft mint halo outside the face. Blurred strokes rather
    // than a gradient, so it is one paint and no shader.
    if (aligned) {
      canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = palette.mint.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    // A thin card edge keeps the dark face reading as a dial on the page in
    // both themes, light and dark.
    canvas.drawCircle(c, r, Paint()..color = palette.card);
    canvas.drawCircle(c, r - 2.5, Paint()..color = palette.deepGreen);

    // Ticks: mint every 5°, gold every 30°.
    for (var i = 0; i < 72; i++) {
      final a = _rad(i * 5);
      final major = i % 6 == 0;
      canvas.drawLine(
        c + _unit(a) * (r - (major ? 20 : 12)),
        c + _unit(a) * (r - 8),
        Paint()
          ..color = major ? palette.gold : palette.mint
          ..strokeWidth = major ? 2.5 : 1,
      );
    }

    // Degrees every 30°, except the one the bearing label would sit on.
    for (var d = 0; d < 360; d += 30) {
      final gap = ((d - angles.kaaba).abs() % 360);
      if (math.min(gap, 360 - gap) < 25) continue;
      _text(
        canvas,
        _number(d),
        c + _unit(_rad(d.toDouble())) * (r - 36),
        palette.onDeepGreen,
        12,
      );
    }

    // The qibla arc: from north round to the bearing. It says how far the
    // qibla is without a second label, and like the rest of the dial it does
    // not move.
    final ka = _rad(angles.kaaba);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 18),
      -math.pi / 2,
      ka,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = palette.gold.withValues(alpha: 0.75),
    );

    // The Kaaba on the dial at its bearing, with the bearing beside it.
    _cube(canvas, c + _unit(ka) * (r - 58), 9);
    // The bearing sits outside the cube, not next to it: at 18 px the two
    // ran together and read as one gold block with a number on it.
    _text(
      canvas,
      kaabaLabel,
      c + _unit(ka) * (r - 30),
      palette.gold,
      11,
      bold: true,
    );

    // The needle: where the phone points. The only thing that moves, so it
    // reaches the Kaaba only when the phone really is facing it.
    final needle = angles.needle;
    if (needle != null) {
      final a = _rad(needle);
      final u = _unit(a);
      final side = Offset(math.cos(a), math.sin(a));
      final tip = c + u * (r - 74);
      final color = aligned ? palette.mint : palette.gold;
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(c.dx + side.dx * 6.5, c.dy + side.dy * 6.5)
          ..lineTo(c.dx - side.dx * 6.5, c.dy - side.dy * 6.5)
          ..close(),
        Paint()..color = color,
      );
      canvas.drawCircle(tip, 2.5, Paint()..color = color);
      canvas.drawLine(
        c,
        c - u * 26,
        Paint()
          ..color = (aligned ? palette.mint : palette.onDeepGreen).withValues(
            alpha: 0.7,
          )
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(c - u * 26, 3.5, Paint()..color = color);
    }

    // Hub: a deep disc with the needle's ring, so the needle reads as turning
    // around a point rather than sliding.
    canvas.drawCircle(c, 8, Paint()..color = palette.deepGreen);
    canvas.drawCircle(
      c,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = aligned ? palette.mint : palette.gold,
    );
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.palette != palette ||
      old.angles != angles ||
      old.aligned != aligned ||
      old.arabicDigits != arabicDigits ||
      old.kaabaLabel != kaabaLabel;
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
                    padding:
                        const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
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
                          style:
                              SakinaType.caption.copyWith(color: palette.muted),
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

/// The sections the shell can show, in bar order.
///
/// The bar is built from the sections a build actually has, so a missing
/// one leaves no gap and no number to renumber: every section is looked up
/// by name, never by position. That is what lets the hadith dataset, the
/// books service and the adhkar corpus arrive or leave without touching a
/// single index.
enum SakinaTab { home, quran, hadith, books, qibla, adhkar, heart, settings }

/// What the books section is called in the bar and on its screen. It says
/// what the screen does — searching books — and not what it does not do.
const String kBooksTabLabel = 'دوّر في الكتب';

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
    this.headingListenable,
    this.cities = const <CityOption>[],
    this.selectedCityId = '',
    this.quranScreen,
    this.hadithScreen,
    this.adhkarScreen,
    this.heartScreen,
    this.booksScreen,
    this.fastingScreen,
    this.zakatScreen,
    this.asmaScreen,
    this.onCitySelected,
    this.onClockFormatChanged,
    this.onDigitsChanged,
    this.settingsValues,
    this.onSettingsFieldTap,
    this.onAdhanToggle,
    this.onAdhanSound,
    this.onAdhanDuration,
    this.onOpenAdhanSound,
    this.onPreviewAdhanSound,
    this.onRecordAdhan,
    this.onImportAdhan,
    this.onTestAdhan,
    this.onOpenNotificationSettings,
    this.onOpenBatterySettings,
    this.onRequestExactAlarms,
    this.onOpenSupport,
    this.onOpenLibrary,
    this.onOpenTasbih,
    this.onOpenBixel,
    this.onOpenFacebook,
    this.onOpenPrivacy,
    this.onOpenTerms,
    this.onContactDeveloper,
    this.onContribute,
    this.initialTab,
    this.onTabSelected,
    this.tabRequests,
    this.updateAvailable = false,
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

  /// The live heading, when the app has one to publish: the qibla screen
  /// follows it without this shell rebuilding for every sample.
  final ValueListenable<double?>? headingListenable;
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

  /// The heart section (مرآة القلب وبوصلة الخير), supplied by the app so this
  /// package stays free of the feature's records. Null means the build has
  /// no heart section, and then the bar has no entry for it either.
  final Widget? heartScreen;

  /// The books search section, supplied by the app because it needs a
  /// service address this package knows nothing about. Null means the
  /// build has no books service and the bar does not offer the tab: a tab
  /// that opens a service which is not there is worse than no tab.
  final Widget? booksScreen;

  /// The fasting section, the zakat calculator and the names of Allah.
  /// They are screens of their own, opened from home and closed with the
  /// back button, not sections in the bar: the bar is already the shape it
  /// should be, and none of the three is a place a person lives in.
  final Widget? fastingScreen;
  final Widget? zakatScreen;
  final Widget? asmaScreen;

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
  final void Function(String soundId)? onAdhanSound;

  /// Called with the chosen alert duration: `10s`, `28s` or `full`.
  final void Function(String durationId)? onAdhanDuration;

  /// Opens «صوت الأذان» on a screen of its own. Null leaves the sound list
  /// inline in settings.
  final VoidCallback? onOpenAdhanSound;
  final void Function(String soundId)? onPreviewAdhanSound;
  final VoidCallback? onRecordAdhan;
  final VoidCallback? onImportAdhan;
  final VoidCallback? onTestAdhan;
  final VoidCallback? onOpenNotificationSettings;
  final VoidCallback? onOpenBatterySettings;
  final VoidCallback? onRequestExactAlarms;
  final VoidCallback? onOpenSupport;

  /// Opens «المكتبة» from settings. Null hides the section.
  final VoidCallback? onOpenLibrary;

  /// Opens the misbaha from the home screen.
  final VoidCallback? onOpenTasbih;

  /// Opens the studio's site from the credit at the bottom of settings.
  final VoidCallback? onOpenBixel;

  /// Opens the studio's Facebook page from the credit in settings.
  final VoidCallback? onOpenFacebook;

  /// Opens the published privacy policy. Null leaves the row out.
  final VoidCallback? onOpenPrivacy;

  /// Opens the published terms of use. Null leaves the row out.
  final VoidCallback? onOpenTerms;

  /// Opens a message to the developer. Null leaves the row out.
  final VoidCallback? onContactDeveloper;

  /// Opens a message about contributing. Null leaves the row out.
  final VoidCallback? onContribute;

  /// The section to open on, when the app remembers where the reader was.
  /// Null opens home. A section that is not in this build's bar falls back
  /// to home, the same way a section that leaves the bar does.
  final SakinaTab? initialTab;

  /// Reports every section the reader moves to, so the app can remember it.
  final void Function(SakinaTab tab)? onTabSelected;

  /// Sections the app asks for, outside the bar: a tapped reminder opens
  /// the adhkar section from here, exactly as if the person had picked it.
  final Stream<SakinaTab>? tabRequests;

  /// A newer build is waiting: the settings tab carries a dot, so the person
  /// sees there is something to do there without opening the section.
  final bool updateAvailable;

  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell> {
  /// Which section is showing, by name. A section can appear or disappear
  /// between builds (the books service set in settings, the hadith dataset
  /// finishing its load), and a stored number would then point at a
  /// neighbour.
  late SakinaTab _selected = widget.initialTab ?? SakinaTab.home;

  StreamSubscription<SakinaTab>? _tabRequests;

  @override
  void initState() {
    super.initState();
    _tabRequests = widget.tabRequests?.listen((tab) {
      if (!mounted) return;
      _select(tab);
    });
  }

  @override
  void dispose() {
    _tabRequests?.cancel();
    super.dispose();
  }

  /// The sections whose content has been built. A section is built on its
  /// first visit and then stays alive in the [IndexedStack]: the Quran's
  /// 1.6 MB text, the adhkar corpus and the hadith index are parsed once,
  /// and coming back to a tab never re-parses them or rebuilds a
  /// controller. Nothing heavy is parsed at app start either, because an
  /// unvisited section holds an empty box.
  /// The section the app opens on is visited from the first frame: an
  /// unvisited section draws an empty box, and opening the app onto one
  /// would show nothing at all.
  late final Set<SakinaTab> _visited = <SakinaTab>{
    SakinaTab.home,
    if (widget.initialTab != null) widget.initialTab!,
  };

  /// The sections this build offers, in bar order.
  List<SakinaTab> get _tabs => <SakinaTab>[
        SakinaTab.home,
        SakinaTab.quran,
        if (widget.hadithScreen != null) SakinaTab.hadith,
        if (widget.booksScreen != null) SakinaTab.books,
        SakinaTab.qibla,
        SakinaTab.adhkar,
        if (widget.heartScreen != null) SakinaTab.heart,
        SakinaTab.settings,
      ];

  void _select(SakinaTab tab) {
    if (_selected != tab) {
      setState(() {
        _selected = tab;
        _visited.add(tab);
      });
      widget.onTabSelected?.call(tab);
      return;
    }
    // Already here: still mark it visited, in case this is the first build.
    if (!_visited.contains(tab)) setState(() => _visited.add(tab));
  }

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

  /// Opens a screen that is not a section of the bar. It goes on the
  /// navigator, so the back button returns to the section the person was
  /// on, and the section underneath stays alive.
  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    // A section that left the bar (the books service cleared) cannot stay
    // selected; the shell shows home until the reader picks again.
    final selected = tabs.contains(_selected) ? _selected : SakinaTab.home;
    final index = tabs.indexOf(selected);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        // Every visited section stays in the tree: switching tabs must not
        // throw away the Quran's parsed text or a reading controller.
        body: IndexedStack(
          index: index,
          children: <Widget>[for (final tab in tabs) _pageFor(tab)],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => _select(tabs[i]),
          destinations: <Widget>[for (final tab in tabs) _destination(tab)],
        ),
      ),
    );
  }

  /// The content of one section. An unvisited section is an empty box: it
  /// is built the first time it is shown, never at app start.
  Widget _pageFor(SakinaTab tab) {
    final built = _visited.contains(tab);
    return switch (tab) {
      SakinaTab.home => SakinaHomeScreen(
          onOpenTasbih: widget.onOpenTasbih,
          prayers: widget.prayers,
          nextPrayer: widget.nextPrayer,
          nextPrayerTime: widget.nextPrayerTime,
          cityName: widget.cityName,
          hijriLabel: widget.hijriLabel,
          showHeart: widget.heartScreen != null,
          onShortcut: _select,
          onOpenFasting: widget.fastingScreen == null
              ? null
              : () => _push(widget.fastingScreen!),
          onOpenZakat: widget.zakatScreen == null
              ? null
              : () => _push(widget.zakatScreen!),
          onOpenAsma: widget.asmaScreen == null
              ? null
              : () => _push(widget.asmaScreen!),
        ),
      SakinaTab.quran => built
          ? (widget.quranScreen ?? const SakinaQuranScreen())
          : const SizedBox.shrink(),
      SakinaTab.hadith => built
          ? (widget.hadithScreen ?? const SizedBox.shrink())
          : const SizedBox.shrink(),
      SakinaTab.books => built
          ? (widget.booksScreen ?? const SizedBox.shrink())
          : const SizedBox.shrink(),
      SakinaTab.qibla => SakinaQiblaScreen(
          qiblaBearingDegrees: widget.qiblaBearingDegrees,
          compassStatus: widget.compassStatus,
          headingDegrees: widget.headingDegrees,
          headingListenable: widget.headingListenable,
          arabicDigits: widget.arabicDigits,
        ),
      SakinaTab.adhkar => built
          ? (widget.adhkarScreen ?? const SakinaAdhkarScreen())
          : const SizedBox.shrink(),
      SakinaTab.heart => built
          ? (widget.heartScreen ?? const SizedBox.shrink())
          : const SizedBox.shrink(),
      SakinaTab.settings => SakinaSettingsScreen(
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
          onAdhanSound: widget.onAdhanSound,
          onAdhanDuration: widget.onAdhanDuration,
          onOpenAdhanSound: widget.onOpenAdhanSound,
          onPreviewAdhanSound: widget.onPreviewAdhanSound,
          onRecordAdhan: widget.onRecordAdhan,
          onImportAdhan: widget.onImportAdhan,
          onTestAdhan: widget.onTestAdhan,
          onOpenNotificationSettings: widget.onOpenNotificationSettings,
          onOpenBatterySettings: widget.onOpenBatterySettings,
          onRequestExactAlarms: widget.onRequestExactAlarms,
          onOpenSupport: widget.onOpenSupport,
          onOpenBixel: widget.onOpenBixel,
          onOpenFacebook: widget.onOpenFacebook,
          onOpenPrivacy: widget.onOpenPrivacy,
          onOpenTerms: widget.onOpenTerms,
          onContactDeveloper: widget.onContactDeveloper,
          onContribute: widget.onContribute,
          onOpenLibrary: widget.onOpenLibrary,
        ),
    };
  }

  /// A small red dot on a bar icon: something waits behind it. It carries no
  /// number, because an update is one thing and not a count.
  Widget _badged(Widget icon, bool show) {
    if (!show) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        icon,
        Positioned(
          top: 0,
          right: 0,
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Color(0xFFD32F2F),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  /// One entry in the bar. The label lives next to the section it names, so
  /// a section that is not in the bar has no label to drift.
  NavigationDestination _destination(SakinaTab tab) => switch (tab) {
        SakinaTab.home => const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'الرئيسية',
          ),
        SakinaTab.quran => const NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: 'القرآن',
          ),
        SakinaTab.hadith => const NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            label: 'الحديث',
          ),
        SakinaTab.books => const NavigationDestination(
            icon: Icon(Icons.search),
            label: kBooksTabLabel,
          ),
        SakinaTab.qibla => const NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            label: 'القبلة',
          ),
        SakinaTab.adhkar => const NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            label: 'الأذكار',
          ),
        SakinaTab.heart => const NavigationDestination(
            icon: Icon(Icons.self_improvement),
            label: 'القلب',
          ),
        SakinaTab.settings => NavigationDestination(
            icon: _badged(
              const Icon(Icons.settings_outlined),
              widget.updateAvailable,
            ),
            label: 'الإعدادات',
          ),
      };
}
