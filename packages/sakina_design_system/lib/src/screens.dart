import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
              SakinaSpacing.xl,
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
/// (`qiblaBearingDegrees(lat, lng)`) for the current city and passed in
/// by the app composition root; needle rotates to it.
class SakinaQiblaScreen extends StatelessWidget {
  const SakinaQiblaScreen({super.key, required this.qiblaBearingDegrees});
  final double qiblaBearingDegrees;
  @override
  Widget build(BuildContext context) => _Page(
        title: 'اتجاه القبلة',
        showSampleBadge: false,
        children: [
          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: CustomPaint(painter: _CompassPainter(qiblaBearingDegrees)),
            ),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          SakinaCard(
            child: Column(
              children: [
                Text(
                  '${qiblaBearingDegrees.toStringAsFixed(0)}° من الشمال',
                  style: SakinaType.title,
                ),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  'زوّر الهاتف حتى يستقر السهم الذهبي لأعلى. '
                  'الزاوية محسوبة محليًا من موقع المدينة الحالية.',
                  textAlign: TextAlign.center,
                  style: SakinaType.body.copyWith(color: SakinaColors.muted),
                ),
              ],
            ),
          ),
        ],
      );
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.degrees);
  final double degrees;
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
    for (var i = 0; i < 72; i++) {
      final a = i * math.pi / 36;
      final long = i % 18 == 0;
      canvas.drawLine(
        c + Offset(math.sin(a), -math.cos(a)) * (r - (long ? 18 : 10)),
        c + Offset(math.sin(a), -math.cos(a)) * (r - 4),
        Paint()
          ..color = long ? SakinaColors.green : SakinaColors.line
          ..strokeWidth = long ? 3 : 1.5,
      );
    }
    final a = degrees * math.pi / 180;
    final tip = c + Offset(math.sin(a), -math.cos(a)) * (r - 34);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = SakinaColors.gold
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 10, Paint()..color = SakinaColors.deepGreen);
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.degrees != degrees;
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
                  const Icon(Icons.chevron_left, color: SakinaColors.muted),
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

/// Settings skeleton: calculation method, madhab, notifications, theme.
class SakinaSettingsScreen extends StatelessWidget {
  const SakinaSettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => _Page(
        title: 'الإعدادات',
        children: [
          SakinaCard(
            padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
            child: Column(
              children: [
                _row(
                  Icons.calculate_outlined,
                  'طريقة الحساب',
                  'الهيئة المصرية العامة للمساحة',
                ),
                _row(Icons.balance_outlined, 'المذهب (العصر)', 'الجمهور'),
                _row(Icons.notifications_outlined, 'تنبيه الأذان', 'مفعّل'),
                _row(Icons.dark_mode_outlined, 'المظهر', 'حسب النظام'),
                _row(Icons.location_on_outlined, 'الموقع',
                    SakinaSampleData.city),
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
  Widget _row(IconData icon, String title, String value) => ListTile(
        minTileHeight: SakinaSpacing.minTouch,
        leading: Icon(icon, color: SakinaColors.green),
        title: Text(
          title,
          style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
        ),
        trailing: Text(
          value,
          style: SakinaType.caption.copyWith(color: SakinaColors.muted),
        ),
      );
}

/// Bottom navigation shell wiring the five screens (RTL order).
/// Prayer/qibla data is real (controller-computed, passed in); the
/// Quran/adhkar/settings screens still show badged sample data.
class SakinaShell extends StatefulWidget {
  const SakinaShell({
    super.key,
    required this.prayers,
    required this.nextPrayer,
    required this.nextPrayerTime,
    required this.cityName,
    required this.hijriLabel,
    required this.qiblaBearingDegrees,
  });
  final List<PrayerEntry> prayers;
  final String nextPrayer;
  final String nextPrayerTime;
  final String cityName;
  final String hijriLabel;
  final double qiblaBearingDegrees;
  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SakinaHomeScreen(
        prayers: widget.prayers,
        nextPrayer: widget.nextPrayer,
        nextPrayerTime: widget.nextPrayerTime,
        cityName: widget.cityName,
        hijriLabel: widget.hijriLabel,
        onShortcut: (i) => setState(() => _index = i),
      ),
      const SakinaQuranScreen(),
      SakinaQiblaScreen(qiblaBearingDegrees: widget.qiblaBearingDegrees),
      const SakinaAdhkarScreen(),
      const SakinaSettingsScreen(),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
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
