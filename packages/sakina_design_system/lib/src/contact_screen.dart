import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'tokens.dart';

/// «تواصل مع المطور» / «ساهم في سكينة»: the address, in a place it can be
/// read and copied.
///
/// The row used to open a `mailto:` link and nothing else. On a phone with no
/// mail app configured that is a tap that does nothing: the address was never
/// on screen, so there was nothing to fall back to. This screen puts the
/// address in text first, offers a copy button that always works, and keeps
/// the mail app as one option rather than the only one.
class SakinaContactScreen extends StatelessWidget {
  const SakinaContactScreen({
    super.key,
    required this.title,
    required this.email,
    this.subject,
    this.onOpenMail,
  });

  /// «تواصل مع المطور» or «ساهم في سكينة».
  final String title;

  final String email;

  /// The subject the mail row would carry, shown so the person can type it
  /// themselves when they copy the address into their own mail app.
  final String? subject;

  /// Opens the phone's mail app. Null hides the button, which is what a build
  /// with no link handling shows.
  final VoidCallback? onOpenMail;

  static const Key copyKey = ValueKey<String>('contact-copy-email');
  static const Key mailKey = ValueKey<String>('contact-open-mail');

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.lg,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            SakinaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الإيميل',
                    style: SakinaType.caption.copyWith(color: palette.muted),
                  ),
                  const SizedBox(height: SakinaSpacing.xs),
                  SelectableText(
                    email,
                    style: SakinaType.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.deepGreen,
                    ),
                  ),
                  if (subject case final subject?) ...[
                    const SizedBox(height: SakinaSpacing.md),
                    Text(
                      'الموضوع',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    const SizedBox(height: SakinaSpacing.xs),
                    SelectableText(subject, style: SakinaType.body),
                  ],
                ],
              ),
            ),
            const SizedBox(height: SakinaSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: copyKey,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: email));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('اتنسخ')),
                  );
                },
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('انسخ الإيميل'),
              ),
            ),
            if (onOpenMail case final openMail?) ...[
              const SizedBox(height: SakinaSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: mailKey,
                  onPressed: openMail,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('افتح تطبيق البريد'),
                ),
              ),
            ],
            const SizedBox(height: SakinaSpacing.lg),
            Text(
              'التطبيق مجاني وبدون إعلانات. لو حابب تساهم في تكاليف النشر أو '
              'التطوير، كلّمنا على الإيميل ده.',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
