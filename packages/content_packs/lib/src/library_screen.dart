/// The library screen: what can be downloaded, what is on the device, and
/// how big each one is.
///
/// One screen, one list, one download at a time per pack. The row says the
/// pack's state in a word, shows a bar while it is arriving, and offers the
/// one action that state has: download, continue, stop, update, or remove.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'pack_manager.dart';

/// A size a person can read: `٧٢٨ كيلو`, `٤٫٨ ميجا`, `١٠٫٦ ميجا`.
///
/// The app draws its own digits elsewhere; [arabicDigits] keeps the sizes
/// on the same footing.
String formatBytes(int bytes, {bool arabicDigits = true}) {
  final String text;
  if (bytes < 1024) {
    text = '$bytes بايت';
  } else if (bytes < 1024 * 1024) {
    text = '${(bytes / 1024).round()} كيلو';
  } else {
    final mega = bytes / (1024 * 1024);
    text = mega >= 100
        ? '${mega.round()} ميجا'
        : '${mega.toStringAsFixed(1).replaceAll('.', '٫')} ميجا';
  }
  return arabicDigits ? toArabicDigits(text) : text;
}

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

/// The same text with its Latin digits as Arabic-Indic ones.
String toArabicDigits(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_arabicDigits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// «المكتبة»: the packs the app can carry.
class SakinaLibraryScreen extends StatelessWidget {
  const SakinaLibraryScreen({
    super.key,
    required this.manager,
    this.arabicDigits = true,
    this.onOpenPack,
  });

  final PackManager manager;

  /// Whether sizes and counts use Arabic-Indic digits, like the rest of the
  /// app.
  final bool arabicDigits;

  /// Opens a pack once it is installed — the tafsir screen uses it to go
  /// straight to the text the reader just downloaded.
  final void Function(PackState state)? onOpenPack;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المكتبة'),
          actions: <Widget>[
            IconButton(
              tooltip: 'تحديث القايمة',
              onPressed: manager.catalogLoading ? null : manager.refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: AnimatedBuilder(
          animation: manager,
          builder: (context, _) => _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final palette = context.palette;
    final packs = manager.packs;
    final installedBytes = <int>[
      for (final state in packs)
        if (state.installed case final record?) record.sizeBytes,
    ].fold<int>(0, (sum, size) => sum + size);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SakinaSpacing.page,
        SakinaSpacing.lg,
        SakinaSpacing.page,
        SakinaSpacing.xl,
      ),
      children: <Widget>[
        Text(
          'التطبيق نازل صغير، والحزم بتنزل لما تحتاجها. '
          'كل حزمة تتحقق من حجمها وبصمتها قبل ما تتثبّت، وتشتغل بعد كده '
          'من غير نت.',
          style: SakinaType.body,
        ),
        const SizedBox(height: SakinaSpacing.sm),
        Text(
          'على الجهاز: ${formatBytes(installedBytes, arabicDigits: arabicDigits)}',
          style: SakinaType.caption.copyWith(color: palette.muted),
        ),
        if (manager.catalogError case final error?) ...<Widget>[
          const SizedBox(height: SakinaSpacing.md),
          SakinaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(error, style: SakinaType.body),
                const SizedBox(height: SakinaSpacing.sm),
                TextButton.icon(
                  onPressed: manager.catalogLoading ? null : manager.refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('جرّب تاني'),
                ),
              ],
            ),
          ),
        ],
        if (manager.catalogLoading && packs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(SakinaSpacing.lg),
            child: Text('بنجيب قايمة الحزم…', style: SakinaType.body),
          ),
        if (packs.isEmpty && !manager.catalogLoading)
          Padding(
            padding: const EdgeInsets.only(top: SakinaSpacing.lg),
            child: Text(
              'مفيش حزم معروضة دلوقتي. اتأكد من النت واضغط «تحديث القايمة».',
              style: SakinaType.body,
            ),
          ),
        const SizedBox(height: SakinaSpacing.md),
        for (final state in packs) ...<Widget>[
          _PackTile(
            state: state,
            arabicDigits: arabicDigits,
            onDownload: () => manager.install(state.id),
            onCancel: () => manager.cancel(state.id),
            onRemove: () => manager.remove(state.id),
            onOpen: onOpenPack == null ? null : () => onOpenPack!(state),
          ),
          const SizedBox(height: SakinaSpacing.sm),
        ],
      ],
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.state,
    required this.arabicDigits,
    required this.onDownload,
    required this.onCancel,
    required this.onRemove,
    this.onOpen,
  });

  final PackState state;
  final bool arabicDigits;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onRemove;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final size = formatBytes(state.totalBytes, arabicDigits: arabicDigits);
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(state.nameAr, style: SakinaType.section),
              ),
              Text(
                size,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ],
          ),
          if (state.entry.descriptionAr.isNotEmpty) ...<Widget>[
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              state.entry.descriptionAr,
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
          const SizedBox(height: SakinaSpacing.sm),
          Text(
            _statusLine(state, arabicDigits: arabicDigits),
            style: SakinaType.body.copyWith(
              color: state.status == PackStatus.failed
                  ? palette.danger
                  : palette.ink,
            ),
          ),
          if (state.status == PackStatus.downloading) ...<Widget>[
            const SizedBox(height: SakinaSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(SakinaRadius.pill),
              child: LinearProgressIndicator(
                value: state.progress == 0 ? null : state.progress,
                minHeight: 6,
                backgroundColor: palette.line,
                color: palette.green,
              ),
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              '${formatBytes(state.received, arabicDigits: arabicDigits)}'
              ' من $size',
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
          const SizedBox(height: SakinaSpacing.sm),
          Wrap(
            spacing: SakinaSpacing.sm,
            children: <Widget>[
              ..._actions(context),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context) {
    switch (state.status) {
      case PackStatus.notInstalled:
      case PackStatus.partial:
        return <Widget>[
          FilledButton.icon(
            onPressed: onDownload,
            icon: const Icon(Icons.download),
            label: Text(
              state.status == PackStatus.partial ? 'كمّل التنزيل' : 'تنزيل',
            ),
          ),
        ];
      case PackStatus.downloading:
        return <Widget>[
          TextButton.icon(
            onPressed: onCancel,
            icon: const Icon(Icons.pause),
            label: const Text('وقف'),
          ),
        ];
      case PackStatus.verifying:
        return const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: SakinaSpacing.sm),
            child: Text('بنتحقق من الملف…', style: SakinaType.caption),
          ),
        ];
      case PackStatus.updateAvailable:
        return <Widget>[
          FilledButton.icon(
            onPressed: onDownload,
            icon: const Icon(Icons.system_update_alt),
            label: const Text('تحديث'),
          ),
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline),
            label: const Text('مسح'),
          ),
        ];
      case PackStatus.installed:
        return <Widget>[
          if (onOpen != null)
            FilledButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('افتح'),
            ),
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline),
            label: const Text('مسح'),
          ),
        ];
      case PackStatus.failed:
        return <Widget>[
          FilledButton.icon(
            onPressed: onDownload,
            icon: const Icon(Icons.refresh),
            label: const Text('جرّب تاني'),
          ),
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline),
            label: const Text('امسح'),
          ),
        ];
    }
  }

  static String _statusLine(PackState state, {required bool arabicDigits}) {
    String percent() => arabicDigits
        ? toArabicDigits('${(state.progress * 100).round()}٪')
        : '${(state.progress * 100).round()}%';
    return switch (state.status) {
      PackStatus.notInstalled => 'مش منزّلة',
      PackStatus.partial =>
        'نزل منها جزء — ${formatBytes(state.received, arabicDigits: arabicDigits)}',
      PackStatus.downloading => 'جاري التنزيل ${percent()}',
      PackStatus.verifying => 'بنتحقق من الحجم والبصمة',
      PackStatus.installed => 'منزّلة وشغالة',
      PackStatus.updateAvailable => 'منزّلة، وفيها تحديث',
      PackStatus.failed => state.message ?? 'التنزيل فشل.',
    };
  }
}
