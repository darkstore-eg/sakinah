import 'package:flutter/services.dart' show Clipboard;
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'quote_verifier.dart';

/// «مدقق الاقتباس»: paste a text, get where it is in the sources we ship.
///
/// The screen answers one question only: is this text in our books and where.
/// It never rewrites the text, never completes a quote and never guesses. When
/// the text is not there it says so in one line.
///
/// [initialText] is how a share from another app arrives; the platform side
/// passes the shared text in. [onOpenSource] adds the «افتح الموضع» button;
/// when it is null the button is not drawn rather than drawn dead.
class SakinaQuoteVerifierScreen extends StatefulWidget {
  const SakinaQuoteVerifierScreen({
    super.key,
    required this.onCheck,
    this.initialText,
    this.onOpenSource,
  });

  /// Runs one check. A test passes a fixture and no database.
  final QuoteVerdict Function(String text) onCheck;

  final String? initialText;
  final void Function(QuoteVerdict verdict)? onOpenSource;

  @override
  State<SakinaQuoteVerifierScreen> createState() =>
      _SakinaQuoteVerifierScreenState();
}

class _SakinaQuoteVerifierScreenState extends State<SakinaQuoteVerifierScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText ?? '',
  );
  QuoteVerdict? _verdict;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() {
        _verdict = const QuoteVerdict(
          found: false,
          kind: QuoteKind.none,
          label: 'الصق النص الأول، وبعدها اضغط تحقق.',
        );
      });
      return;
    }
    setState(() => _verdict = widget.onCheck(text));
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    _controller.text = text;
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final verdict = _verdict;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مدقق الاقتباس')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.lg,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            children: [
              Text(
                'الصق نص واعرف هو موجود في الكتب اللي معاك ولا لأ، وفين بالظبط.',
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
              const SizedBox(height: SakinaSpacing.md),
              TextField(
                controller: _controller,
                textDirection: TextDirection.rtl,
                minLines: 3,
                maxLines: 8,
                decoration: InputDecoration(
                  hintText: 'الصق النص هنا…',
                  filled: true,
                  fillColor: palette.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(SakinaRadius.md),
                    borderSide: BorderSide(color: palette.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(SakinaRadius.md),
                    borderSide: BorderSide(color: palette.line),
                  ),
                ),
              ),
              const SizedBox(height: SakinaSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _paste,
                      icon: const Icon(Icons.content_paste),
                      label: const Text('الصق'),
                    ),
                  ),
                  const SizedBox(width: SakinaSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: _check,
                      child: const Text('تحقق'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: SakinaSpacing.md),
              if (verdict != null)
                _VerdictView(
                  verdict: verdict,
                  onOpenSource: widget.onOpenSource,
                ),
              const SizedBox(height: SakinaSpacing.lg),
              Text(
                'بنطابق النص مع الكتب اللي معاك حرفيًا. لو النص مش موجود زي ما هو، '
                'بنقولك مش لاقينه ومش بنكمّل الاقتباس.',
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
              const SizedBox(height: SakinaSpacing.sm),
              // Required by the Tanzil licence: the source is named and the
              // link is shown wherever the Quran text is used.
              Text(
                'نص المصحف: مشروع تنزيل (tanzil.net)',
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerdictView extends StatelessWidget {
  const _VerdictView({required this.verdict, this.onOpenSource});

  final QuoteVerdict verdict;
  final void Function(QuoteVerdict verdict)? onOpenSource;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (!verdict.found) {
      return SakinaCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.search_off, color: palette.muted),
            const SizedBox(width: SakinaSpacing.sm),
            Expanded(
              child: Text(
                verdict.label,
                style: SakinaType.body.copyWith(color: palette.ink),
              ),
            ),
          ],
        ),
      );
    }
    final icon = switch (verdict.kind) {
      QuoteKind.quran => Icons.menu_book,
      QuoteKind.hadith => Icons.format_quote,
      QuoteKind.quoted => Icons.format_quote,
      QuoteKind.scholar => Icons.person_outline,
      QuoteKind.none => Icons.search_off,
    };
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: palette.ink),
              const SizedBox(width: SakinaSpacing.sm),
              Expanded(
                child: Text(
                  verdict.label,
                  style: SakinaType.body.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (verdict.sourceLine.isNotEmpty) ...[
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              verdict.sourceLine,
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
          if (verdict.matched.isNotEmpty) ...[
            const SizedBox(height: SakinaSpacing.sm),
            Text(
              'النص زي ما هو في المصدر:',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              verdict.matched,
              style: SakinaType.body.copyWith(color: palette.ink),
            ),
          ],
          if (onOpenSource != null) ...[
            const SizedBox(height: SakinaSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => onOpenSource!(verdict),
                icon: const Icon(Icons.open_in_new),
                label: const Text('افتح الموضع'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
