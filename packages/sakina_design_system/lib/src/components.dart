import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Visible marker for placeholder data. Every SAMPLE value on screen
/// carries this badge until real data is wired in.
class SampleBadge extends StatelessWidget {
  const SampleBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: palette.gold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
        border: Border.all(color: palette.gold),
      ),
      child: Text(
        'SAMPLE — بيانات نموذجية',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
        child: Row(
          children: [
            Expanded(child: Text(text, style: SakinaType.section)),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class SakinaCard extends StatelessWidget {
  const SakinaCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(SakinaSpacing.md),
          child: child,
        ),
      );
}

/// One prayer row. [isNext] highlights with the single gold accent.
class PrayerRow extends StatelessWidget {
  const PrayerRow({
    super.key,
    required this.name,
    required this.time,
    this.isNext = false,
    this.bellOn = true,
    this.onBellTap,
    this.bellTooltip = 'تنبيه الأذان',
  });
  final String name;
  final String time; // pre-formatted by prayer_logic, e.g. "٠٥:١٢"
  final bool isNext;
  final bool bellOn;
  final VoidCallback? onBellTap;

  /// Shown on the bell when there is no handler: why this row has none.
  final String bellTooltip;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = isNext ? palette.onDeepGreen : palette.ink;
    return Container(
      constraints: const BoxConstraints(minHeight: SakinaSpacing.minTouch),
      padding: const EdgeInsets.symmetric(horizontal: SakinaSpacing.md),
      decoration: BoxDecoration(
        color: isNext ? palette.deepGreen : Colors.transparent,
        borderRadius: BorderRadius.circular(SakinaRadius.md),
      ),
      child: Row(
        children: [
          if (isNext)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsetsDirectional.only(end: 10),
              decoration: BoxDecoration(
                color: palette.gold,
                shape: BoxShape.circle,
              ),
            ),
          Expanded(
            child: Text(
              name,
              style: SakinaType.body.copyWith(
                color: fg,
                fontWeight: isNext ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(time, style: SakinaType.clock.copyWith(color: fg)),
          if (onBellTap != null)
            IconButton(
              onPressed: onBellTap,
              tooltip: bellOn ? 'تنبيه الأذان مفعّل' : 'تنبيه الأذان مقفول',
              icon: Icon(
                bellOn
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                color: isNext
                    ? palette.gold
                    : (bellOn ? palette.green : palette.muted),
                size: 20,
              ),
            )
          else
            // No notification handler in this build: show the state, not
            // a button that swallows the tap.
            Tooltip(
              message: bellTooltip,
              child: Icon(
                Icons.notifications_off_outlined,
                color: (isNext ? palette.onDeepGreen : palette.muted)
                    .withValues(alpha: 0.4),
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}

/// Big tappable tile for home shortcuts (Quran / adhkar / qibla / settings).
class ShortcutTile extends StatelessWidget {
  const ShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SakinaCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SakinaRadius.md),
        child: SizedBox(
          height: 92,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: palette.green, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                style: SakinaType.caption.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Visible marker for a control that exists on screen but has no
/// behaviour yet. A dead button is what a user reports as broken, so
/// anything not wired says so instead of doing nothing silently.
class NotReadyBadge extends StatelessWidget {
  const NotReadyBadge({super.key, this.label = 'قريبًا'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: palette.line.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(SakinaRadius.pill),
      ),
      child: Text(
        label,
        style: SakinaType.caption.copyWith(color: palette.muted),
      ),
    );
  }
}
