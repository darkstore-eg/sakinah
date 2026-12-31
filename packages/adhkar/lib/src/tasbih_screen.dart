/// The misbaha screen: one big button, a count that survives closing the
/// app, a reset, the four dhikr, and an optional target.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'tasbih.dart';

/// Arabic-Indic digits, matching the rest of the app's setting.
String _number(int value, bool arabicDigits) {
  final latin = value.toString();
  if (!arabicDigits) return latin;
  const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return latin.split('').map((d) => arabic[int.parse(d)]).join();
}

/// Counts one dhikr at a time.
///
/// The whole screen is one tap target: a person counting after a prayer is
/// not looking at the phone, so the button is the biggest thing on it and
/// every tap is saved before the next one arrives.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({
    super.key,
    required this.store,
    this.arabicDigits = true,
    this.onHaptic,
  });

  final TasbihStore store;
  final bool arabicDigits;

  /// The light tap under the finger on every count. Injectable so a test
  /// can count the buzzes instead of asking the platform for a vibration.
  final VoidCallback? onHaptic;

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  TasbihState? _state;

  /// Guards the save: two taps inside one write must not race each other
  /// and land on the same count.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = await widget.store.load();
    if (!mounted) return;
    setState(() => _state = state);
  }

  void _buzz() => (widget.onHaptic ?? HapticFeedback.selectionClick)();

  Future<void> _tap() async {
    final state = _state;
    if (state == null || _saving) return;
    _buzz();
    // The count moves on screen at once; the write follows. A storage
    // failure leaves the number the person just saw rather than dropping a
    // tap they already made.
    setState(() => _state = state.withTap());
    _saving = true;
    try {
      final saved = await widget.store.tap();
      if (!mounted) return;
      setState(() => _state = saved);
    } on Object {
      // Keep what is on screen; the next tap retries the write.
    } finally {
      _saving = false;
    }
  }

  Future<void> _reset() async {
    setState(() => _state = (_state ?? const TasbihState()).withReset());
    final saved = await widget.store.reset();
    if (!mounted) return;
    setState(() => _state = saved);
  }

  Future<void> _select(TasbihDhikr dhikr) async {
    setState(() => _state = (_state ?? const TasbihState()).withDhikr(dhikr));
    final saved = await widget.store.select(dhikr);
    if (!mounted) return;
    setState(() => _state = saved);
  }

  Future<void> _setTarget(int? target) async {
    setState(() => _state = (_state ?? const TasbihState()).withTarget(target));
    final saved = await widget.store.setTarget(target);
    if (!mounted) return;
    setState(() => _state = saved);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = _state;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('المسبحة')),
        body: SafeArea(
          child: state == null
              ? const Center(child: Text('…', style: SakinaType.body))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    SakinaSpacing.page,
                    SakinaSpacing.md,
                    SakinaSpacing.page,
                    SakinaSpacing.xl,
                  ),
                  children: [
                    _DhikrPicker(
                      selected: state.dhikr,
                      onSelect: _select,
                    ),
                    const SizedBox(height: SakinaSpacing.lg),
                    Center(
                      child: Text(
                        state.dhikr.labelAr,
                        style: SakinaType.title.copyWith(
                          color: palette.deepGreen,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    Center(
                      child: _CounterButton(
                        count: _number(state.count, widget.arabicDigits),
                        reached: state.reachedTarget,
                        onTap: _tap,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    Center(
                      child: Text(
                        _progressLine(state),
                        style: SakinaType.body.copyWith(color: palette.muted),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.lg),
                    const SectionTitle('العدد المستهدف'),
                    _TargetPicker(
                      target: state.target,
                      arabicDigits: widget.arabicDigits,
                      onSelect: _setTarget,
                    ),
                    const SizedBox(height: SakinaSpacing.lg),
                    OutlinedButton.icon(
                      onPressed: state.count == 0 ? null : _reset,
                      icon: const Icon(Icons.refresh),
                      label: const Text('تصفير'),
                    ),
                    const SizedBox(height: SakinaSpacing.sm),
                    Text(
                      'العدد بيتحفظ لوحديه لكل ذكر، ويفضل زي ما هو لو قفلت '
                      'التطبيق.',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String _progressLine(TasbihState state) {
    final target = state.target;
    if (target == null) return 'من غير عدد مستهدف';
    if (state.reachedTarget) {
      return 'بلغت ${_number(target, widget.arabicDigits)} — '
          'تقبّل الله. تقدر تكمّل أو تصفّر.';
    }
    return 'من ${_number(target, widget.arabicDigits)} — '
        'باقي ${_number(target - state.count, widget.arabicDigits)}';
  }
}

/// The big circle. The whole area is the tap target, and the number is the
/// only thing that changes on it.
class _CounterButton extends StatelessWidget {
  const _CounterButton({
    required this.count,
    required this.reached,
    required this.onTap,
  });

  final String count;
  final bool reached;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: 'عدّة التسبيح',
      value: count,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 240,
          height: 240,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: reached ? palette.deepGreen : palette.green,
            border: Border.all(
              color: reached ? palette.gold : palette.mintSurface,
              width: 3,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                count,
                style: const TextStyle(
                  fontSize: 68,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: SakinaSpacing.xs),
              Text(
                reached ? 'تم ✓' : 'دوس للتسبيح',
                style: SakinaType.caption.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The four dhikr, as chips: one tap switches the phrase and its own count
/// comes back with it.
class _DhikrPicker extends StatelessWidget {
  const _DhikrPicker({required this.selected, required this.onSelect});

  final TasbihDhikr selected;
  final void Function(TasbihDhikr dhikr) onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: SakinaSpacing.sm,
        runSpacing: SakinaSpacing.sm,
        children: [
          for (final dhikr in TasbihDhikr.values)
            ChoiceChip(
              label: Text(dhikr.labelAr),
              selected: dhikr == selected,
              onSelected: (_) => onSelect(dhikr),
            ),
        ],
      );
}

/// 33, 100, or no target at all.
class _TargetPicker extends StatelessWidget {
  const _TargetPicker({
    required this.target,
    required this.arabicDigits,
    required this.onSelect,
  });

  final int? target;
  final bool arabicDigits;
  final void Function(int? target) onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: SakinaSpacing.sm,
        runSpacing: SakinaSpacing.sm,
        children: [
          for (final value in tasbihTargets)
            ChoiceChip(
              label: Text(_number(value, arabicDigits)),
              selected: target == value,
              onSelected: (_) => onSelect(value),
            ),
          ChoiceChip(
            label: const Text('بدون'),
            selected: target == null,
            onSelected: (_) => onSelect(null),
          ),
        ],
      );
}
