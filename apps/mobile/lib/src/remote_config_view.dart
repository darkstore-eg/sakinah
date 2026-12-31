import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'remote_config.dart';

/// The banner at the top of home for an announcement the person has not
/// seen yet.
///
/// It carries the title and the first two lines of the body; the whole text
/// lives on [RemoteAnnouncementScreen]. The close button is its own target
/// so a person can dismiss the banner without opening anything.
class RemoteAnnouncementBanner extends StatelessWidget {
  const RemoteAnnouncementBanner({
    super.key,
    required this.announcement,
    required this.onOpen,
    required this.onDismiss,
  });

  final Announcement announcement;

  /// Opens the details. The app marks the announcement seen at this point.
  final VoidCallback onOpen;

  /// Hides the banner. Also marks it seen: a dismissed banner that comes
  /// back on the next launch is a nag.
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SakinaSpacing.page,
        SakinaSpacing.sm,
        SakinaSpacing.page,
        0,
      ),
      child: Material(
        color: palette.deepGreen,
        borderRadius: BorderRadius.circular(SakinaRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.md,
              SakinaSpacing.sm,
              SakinaSpacing.xs,
              SakinaSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: SakinaSpacing.xs),
                  child: Icon(Icons.campaign_outlined, color: palette.gold),
                ),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        announcement.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SakinaType.body.copyWith(
                          color: palette.onDeepGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (announcement.body.isNotEmpty) ...[
                        const SizedBox(height: SakinaSpacing.xs),
                        Text(
                          announcement.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SakinaType.caption.copyWith(
                            color: palette.mint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إخفاء',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDismiss,
                  icon: Icon(Icons.close, size: 18, color: palette.mint),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The banner for a build that is older than the config file allows. It
/// opens the update screen; it never blocks the app, because a prayer app
/// that refuses to open is worse than an old one.
class RemoteUpdateBanner extends StatelessWidget {
  const RemoteUpdateBanner({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SakinaSpacing.page,
        SakinaSpacing.sm,
        SakinaSpacing.page,
        0,
      ),
      child: Material(
        color: palette.gold,
        borderRadius: BorderRadius.circular(SakinaRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SakinaSpacing.md,
              vertical: SakinaSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(Icons.system_update_alt, color: palette.deepGreen),
                const SizedBox(width: SakinaSpacing.sm),
                Expanded(
                  child: Text(
                    'فيه نسخة جديدة من التطبيق — اضغط عشان تحدّث',
                    style: SakinaType.body.copyWith(
                      color: palette.deepGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The whole announcement: title, date, body, and the link when the file
/// carried an https one.
class RemoteAnnouncementScreen extends StatelessWidget {
  const RemoteAnnouncementScreen({
    super.key,
    required this.announcement,
    this.onClose,
    this.onOpenLink,
  });

  final Announcement announcement;
  final VoidCallback? onClose;

  /// Opens the announcement's link. Null when there is no link, or when
  /// this build cannot open one.
  final void Function(Uri url)? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final date = announcement.date;
    final link = announcement.link;
    final open = onOpenLink;
    return Scaffold(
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
                Expanded(
                  child: Text(announcement.title, style: SakinaType.display),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: onClose,
                  icon: Icon(Icons.close, color: palette.muted),
                ),
              ],
            ),
            if (date != null) ...[
              const SizedBox(height: SakinaSpacing.xs),
              Text(
                _dateLabel(date),
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ],
            const SizedBox(height: SakinaSpacing.lg),
            SakinaCard(
              child: Text(
                announcement.body.isEmpty
                    ? 'مفيش تفاصيل أكتر للإعلان ده.'
                    : announcement.body,
                style: SakinaType.body,
              ),
            ),
            if (link != null && open != null) ...[
              const SizedBox(height: SakinaSpacing.lg),
              FilledButton.icon(
                onPressed: () => open(link),
                icon: const Icon(Icons.open_in_new),
                label: const Text('افتح اللينك'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// `2026-12-31` as it was written, without a timezone shift.
  static String _dateLabel(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}

/// What the app shows instead of itself while the config file carries a
/// maintenance message.
///
/// Deliberately small: the name, the team's own words, and nothing that
/// pretends to work. It is not a gate — closing and reopening the app after
/// the message is removed brings everything back.
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(SakinaSpacing.page),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  kAppNameAr,
                  style: SakinaType.display.copyWith(color: palette.deepGreen),
                ),
                const SizedBox(height: SakinaSpacing.lg),
                SakinaCard(
                  child: Column(
                    children: [
                      Icon(
                        Icons.construction_outlined,
                        color: palette.gold,
                        size: 32,
                      ),
                      const SizedBox(height: SakinaSpacing.sm),
                      Text(
                        message,
                        style: SakinaType.body,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: SakinaSpacing.lg),
                Text(
                  'التطبيق راجع حالًا. اقفل الصفحة وافتحها تاني بعد شوية.',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
