import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'tokens.dart';

/// The studio behind the app.
const String kBixelName = 'بكسل · Bixel';

/// Its site: the one place that lists every app it makes.
const String kBixelUrl = 'https://bixel-studio.pages.dev';

/// The studio's page, for news of what it is building next.
const String kBixelFacebookUrl =
    'https://www.facebook.com/profile.php?id=61598308679418';

/// The mark, shipped with this package so every screen that credits the
/// studio shows the same one.
const String kBixelLogoAsset =
    'packages/sakina_design_system/assets/bixel-logo.png';

/// Who made this app, and where to find the rest of them.
///
/// It sits at the bottom of settings, after everything the reader came for:
/// a credit is information, not a control, and it must not push a setting
/// down the screen. The link is a separate row with a chevron, so the mark
/// itself is not a hidden tap target.
class BixelCredit extends StatelessWidget {
  const BixelCredit({super.key, this.onOpenSite, this.onOpenFacebook});

  /// Opens [kBixelUrl] in the browser. Null leaves the row badged as not
  /// ready instead of looking tappable and doing nothing.
  final VoidCallback? onOpenSite;

  /// Opens [kBixelFacebookUrl]. Behaves like [onOpenSite].
  final VoidCallback? onOpenFacebook;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SakinaCard(
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(SakinaRadius.sm),
                child: Image.asset(
                  kBixelLogoAsset,
                  width: 44,
                  height: 44,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: SakinaSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'من تطوير $kBixelName',
                      style: SakinaType.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'تطبيقات وألعاب عربية نافعة',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: SakinaSpacing.sm),
        _LinkRow(
          icon: Icons.apps_outlined,
          title: 'مزيد من التطبيقات',
          subtitle: 'bixel-studio.pages.dev',
          onTap: onOpenSite,
        ),
        const SizedBox(height: SakinaSpacing.sm),
        _LinkRow(
          icon: Icons.facebook,
          title: 'تابعنا على فيسبوك',
          subtitle: 'أخبار تطبيقات بكسل الجديدة',
          onTap: onOpenFacebook,
        ),
      ],
    );
  }
}

/// One row that leaves the app. Always tappable and always with a chevron:
/// the link works, and the only question is whether this phone has
/// something to open it with. When it does not, the tap says so.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SakinaCard(
      padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
      child: ListTile(
        minTileHeight: SakinaSpacing.minTouch,
        leading: Icon(icon, color: palette.green),
        title: Text(
          title,
          style: SakinaType.body.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          style: SakinaType.caption.copyWith(color: palette.muted),
        ),
        trailing: Icon(Icons.chevron_left, color: palette.muted),
        onTap: onTap ?? () => _sayNoOpener(context),
      ),
    );
  }

  static void _sayNoOpener(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('مش لاقي تطبيق يفتح الرابط')),
    );
  }
}
