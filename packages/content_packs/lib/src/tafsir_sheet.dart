/// The tafsir sheet: what opens under the ayah when «تفسير» is tapped.
///
/// The three texts sit in one row of chips; the chosen one is shown under
/// them, and a text that is not on the device says how big it is and offers
/// to download it rather than a blank page. The choice is remembered, so
/// the next ayah opens on the same tafsir without asking again.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'library_screen.dart' show formatBytes, toArabicDigits;

/// One tafsir the sheet can offer.
final class TafsirOption {
  const TafsirOption({
    required this.id,
    required this.nameAr,
    required this.installed,
    this.authorAr = '',
    this.sizeBytes,
  });

  final String id;
  final String nameAr;

  /// Whether its text is on the device right now.
  final bool installed;

  final String authorAr;

  /// The download size, for a text that is not installed yet.
  final int? sizeBytes;
}

/// The sheet itself. The app owns where the text comes from and where a
/// download happens; this widget only shows them.
class SakinaTafsirSheet extends StatefulWidget {
  const SakinaTafsirSheet({
    super.key,
    required this.reference,
    required this.options,
    required this.initialId,
    required this.read,
    this.onMakeDefault,
    this.onDownload,
    this.coverage,
    this.arabicDigits = true,
  });

  /// «سورة البقرة • آية ٢٥٥», the line above the text.
  final String reference;

  final List<TafsirOption> options;

  /// The tafsir to open on: the reader's stored choice, or the first text
  /// that is on the device.
  final String initialId;

  /// The text of one ayah in one edition, or null when this edition has no
  /// row for it.
  final String? Function(String editionId) read;

  /// Called when the reader says "خلي ده الافتراضي".
  final void Function(String editionId)? onMakeDefault;

  /// Called with a text that is not on the device. The app opens the
  /// library; the sheet is closed first.
  final void Function(TafsirOption option)? onDownload;

  /// The group of ayat an edition's text covers, when it explains a group
  /// together. Null when the text is this ayah's alone, and when the build
  /// has nothing to ask.
  final ({int from, int to})? Function(String editionId)? coverage;

  final bool arabicDigits;

  @override
  State<SakinaTafsirSheet> createState() => _SakinaTafsirSheetState();
}

class _SakinaTafsirSheetState extends State<SakinaTafsirSheet> {
  late String _selected = _firstAvailable();

  String _firstAvailable() {
    for (final option in widget.options) {
      if (option.id == widget.initialId) return option.id;
    }
    for (final option in widget.options) {
      if (option.installed) return option.id;
    }
    return widget.options.isEmpty ? '' : widget.options.first.id;
  }

  TafsirOption? get _option {
    for (final option in widget.options) {
      if (option.id == _selected) return option;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final option = _option;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          SakinaSpacing.page,
          SakinaSpacing.md,
          SakinaSpacing.page,
          SakinaSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(widget.reference, style: SakinaType.section),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (widget.options.isEmpty)
              Text(
                'مفيش تفسير متاح في النسخة دي.',
                style: SakinaType.body.copyWith(color: palette.muted),
              )
            else
              Wrap(
                spacing: SakinaSpacing.sm,
                children: <Widget>[
                  for (final option in widget.options)
                    ChoiceChip(
                      label: Text(option.nameAr),
                      selected: option.id == _selected,
                      onSelected: (_) => setState(() => _selected = option.id),
                    ),
                ],
              ),
            const SizedBox(height: SakinaSpacing.md),
            if (option != null) _content(context, option),
          ],
        ),
      ),
    );
  }

  /// «النص ده بيشرح الآيات ١–٧»: said only when the edition really repeats
  /// one text across a group, so the heading above it is not a claim the
  /// text does not make.
  String _coverageLine(({int from, int to}) covered) {
    String number(int value) =>
        widget.arabicDigits ? toArabicDigits('$value') : '$value';
    return 'النص ده بيشرح الآيات ${number(covered.from)}–${number(covered.to)}';
  }

  Widget _content(BuildContext context, TafsirOption option) {
    final palette = context.palette;
    if (!option.installed) {
      final size = option.sizeBytes;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('${option.nameAr} مش منزّل على جهازك.', style: SakinaType.body),
          if (size != null) ...<Widget>[
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              'حجمه ${formatBytes(size, arabicDigits: widget.arabicDigits)}، '
              'وبينزل مرة واحدة ويشتغل بعدها من غير نت.',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
          const SizedBox(height: SakinaSpacing.sm),
          FilledButton.icon(
            onPressed: widget.onDownload == null
                ? null
                : () {
                    Navigator.of(context).pop();
                    widget.onDownload!(option);
                  },
            icon: const Icon(Icons.download),
            label: const Text('نزّله من المكتبة'),
          ),
        ],
      );
    }

    final text = widget.read(option.id);
    final isDefault = option.id == widget.initialId;
    final covered = text == null ? null : widget.coverage?.call(option.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (covered != null)
          Padding(
            padding: const EdgeInsets.only(bottom: SakinaSpacing.xs),
            child: Text(
              _coverageLine(covered),
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: SingleChildScrollView(
            child: text == null
                ? Text(
                    'مفيش تفسير للآية دي في ${option.nameAr}.',
                    style: SakinaType.body.copyWith(color: palette.muted),
                  )
                : SelectableText(text, style: SakinaType.body),
          ),
        ),
        const SizedBox(height: SakinaSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                option.authorAr.isEmpty ? option.nameAr : option.authorAr,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ),
            if (!isDefault && widget.onMakeDefault != null)
              TextButton.icon(
                onPressed: () {
                  widget.onMakeDefault!(option.id);
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.check),
                label: const Text('خلي ده الافتراضي'),
              ),
          ],
        ),
      ],
    );
  }
}
