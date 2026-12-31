/// The names of Allah: a grid of the ninety-nine, and what the source says
/// under each one.
///
/// The screen shows where the list comes from before it shows the list. A
/// name opens a sheet with its number and the source, and with the one line
/// that matters: the explanation waits for a verified reference. The app
/// does not explain a name of Allah on its own authority.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'names.dart';

/// The line under the title.
const String kAsmaIntroAr =
    'الأسماء التسعة والتسعين كما وردت في الرواية، بترتيبها. اضغط على أي اسم '
    'تشوف رقمه ومصدر القائمة.';

class AsmaScreen extends StatelessWidget {
  const AsmaScreen({super.key, this.arabicDigits = true});

  final bool arabicDigits;

  String _d(String text) {
    if (!arabicDigits) return text;
    const latin = '0123456789';
    const indic = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final index = latin.indexOf(char);
      buffer.write(index == -1 ? char : indic[index]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('أسماء الله الحسنى')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          SakinaSpacing.page,
          SakinaSpacing.md,
          SakinaSpacing.page,
          SakinaSpacing.xl,
        ),
        children: <Widget>[
          Text(
            kAsmaIntroAr,
            style: SakinaType.body.copyWith(color: palette.muted),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: SakinaSpacing.sm,
            crossAxisSpacing: SakinaSpacing.sm,
            childAspectRatio: 1.05,
            children: <Widget>[
              for (final name in kAsmaNames)
                _NameTile(
                  name: name,
                  digits: _d('${name.index}'),
                  onTap: () => _open(context, name),
                ),
            ],
          ),
          const SizedBox(height: SakinaSpacing.lg),
          SakinaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('المصدر', style: SakinaType.section),
                const SizedBox(height: SakinaSpacing.xs),
                Text(kAsmaSourceAr, style: SakinaType.body),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  kAsmaGradeAr,
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  kAsmaMeaningPendingAr,
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, AsmaName name) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.sm,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(name.nameAr, style: SakinaType.display),
                    ),
                    Text(
                      '${_d('${name.index}')} / ${_d('99')}',
                      style: SakinaType.caption.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: SakinaSpacing.md),
                Text(
                  kAsmaMeaningPendingAr,
                  style: SakinaType.body.copyWith(color: palette.ink),
                ),
                const SizedBox(height: SakinaSpacing.md),
                Text(
                  kAsmaGradeAr,
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  kAsmaSourceAr,
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NameTile extends StatelessWidget {
  const _NameTile({
    required this.name,
    required this.digits,
    required this.onTap,
  });

  final AsmaName name;
  final String digits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SakinaRadius.sm),
        side: BorderSide(color: palette.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SakinaRadius.sm),
        child: Padding(
          padding: const EdgeInsets.all(SakinaSpacing.xs),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // A long name shrinks to fit instead of overflowing: the tile
              // has a fixed height, and «ذو الجلال والإكرام» is much longer
              // than «الحق».
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name.nameAr,
                    textAlign: TextAlign.center,
                    style: SakinaType.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                digits,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
