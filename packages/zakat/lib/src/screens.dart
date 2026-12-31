/// The zakat screen: what a person owns in, the nisab and the due out.
///
/// The screen shows its work — every figure that went into the total is on
/// it — and it says plainly that it is a calculator and not a ruling. The
/// gold price is a field, never a guess: nothing here reaches the network.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'calculator.dart';

/// The line under the title.
const String kZakatIntroAr =
    'اكتب اللي بتملكه النهاردة، وسعر جرام الذهب عيار ٢٤ من السوق. '
    'الحاسبة بتحسب النصاب والزكاة، وبس.';

/// The disclaimer at the bottom. It has to be read before the number is
/// trusted, so it is not in small grey type only.
const String kZakatDisclaimerAr =
    'الحاسبة تقديرية، مش فتوى. النصاب ٨٥ جرام من الذهب الخالص (عيار ٢٤)، '
    'والزكاة ٢٫٥٪ من المال بعد خصم الديون المستحقة. الزكاة بتجب بعد مرور '
    'حول كامل على بلوغ النصاب، وفي أموال وديون ليها أحكام مختلفة — راجع '
    'عالم في حالتك.';

class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key, this.arabicDigits = true});

  final bool arabicDigits;

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final _cash = TextEditingController();
  final _goldGrams = TextEditingController();
  final _goldPrice = TextEditingController();
  final _silverGrams = TextEditingController();
  final _silverPrice = TextEditingController();
  final _business = TextEditingController();
  final _debts = TextEditingController();

  GoldKarat _goldKarat = GoldKarat.k21;
  SilverPurity _silverPurity = SilverPurity.s925;

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _cash,
      _goldGrams,
      _goldPrice,
      _silverGrams,
      _silverPrice,
      _business,
      _debts,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double _value(TextEditingController controller) =>
      parseAmount(controller.text) ?? 0;

  bool _bad(TextEditingController controller) =>
      parseAmount(controller.text) == null;

  String _money(double value) =>
      formatMoney(value, arabicDigits: widget.arabicDigits);

  ZakatInput get _input => ZakatInput(
        cash: _value(_cash),
        goldGrams: _value(_goldGrams),
        goldKarat: _goldKarat,
        goldPricePerGram: _value(_goldPrice),
        silverGrams: _value(_silverGrams),
        silverPurity: _silverPurity,
        silverPricePerGram: _value(_silverPrice),
        businessAssets: _value(_business),
        debts: _value(_debts),
      );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final result = calculateZakat(_input);
    return Scaffold(
      appBar: AppBar(title: const Text('حاسبة الزكاة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          SakinaSpacing.page,
          SakinaSpacing.md,
          SakinaSpacing.page,
          SakinaSpacing.xl,
        ),
        children: <Widget>[
          Text(
            kZakatIntroAr,
            style: SakinaType.body.copyWith(color: palette.muted),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          const SectionTitle('الفلوس'),
          SakinaCard(
            child: _AmountField(
              label: 'النقود (كاش وفي البنك)',
              controller: _cash,
              invalid: _bad(_cash),
              onChanged: _recompute,
            ),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          const SectionTitle('الذهب'),
          SakinaCard(
            child: Column(
              children: <Widget>[
                _AmountField(
                  label: 'الوزن بالجرام',
                  controller: _goldGrams,
                  invalid: _bad(_goldGrams),
                  onChanged: _recompute,
                ),
                const SizedBox(height: SakinaSpacing.md),
                _KaratRow(
                  label: 'العيار',
                  value: _goldKarat,
                  values: GoldKarat.values,
                  labelOf: (karat) => 'عيار ${karat.labelAr}',
                  onChanged: (karat) {
                    if (karat == null) return;
                    setState(() => _goldKarat = karat);
                  },
                ),
                const SizedBox(height: SakinaSpacing.md),
                _AmountField(
                  label: 'سعر جرام الذهب عيار ٢٤',
                  controller: _goldPrice,
                  invalid: _bad(_goldPrice),
                  onChanged: _recompute,
                  helper: 'من السوق النهاردة — التطبيق مش بيجيب سعر',
                ),
              ],
            ),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          const SectionTitle('الفضة'),
          SakinaCard(
            child: Column(
              children: <Widget>[
                _AmountField(
                  label: 'الوزن بالجرام',
                  controller: _silverGrams,
                  invalid: _bad(_silverGrams),
                  onChanged: _recompute,
                ),
                const SizedBox(height: SakinaSpacing.md),
                _KaratRow(
                  label: 'العيار',
                  value: _silverPurity,
                  values: SilverPurity.values,
                  labelOf: (purity) => 'عيار ${purity.labelAr}',
                  onChanged: (purity) {
                    if (purity == null) return;
                    setState(() => _silverPurity = purity);
                  },
                ),
                const SizedBox(height: SakinaSpacing.md),
                _AmountField(
                  label: 'سعر جرام الفضة عيار ٩٩٩',
                  controller: _silverPrice,
                  invalid: _bad(_silverPrice),
                  onChanged: _recompute,
                ),
              ],
            ),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          const SectionTitle('التجارة والديون'),
          SakinaCard(
            child: Column(
              children: <Widget>[
                _AmountField(
                  label: 'عروض التجارة (قيمة البضاعة)',
                  controller: _business,
                  invalid: _bad(_business),
                  onChanged: _recompute,
                ),
                const SizedBox(height: SakinaSpacing.md),
                _AmountField(
                  label: 'ديون عليك ومستحقة الآن',
                  controller: _debts,
                  invalid: _bad(_debts),
                  onChanged: _recompute,
                  helper: 'اللي مطلوب سداده دلوقتي، مش أقساط السنة الجاية',
                ),
              ],
            ),
          ),
          const SizedBox(height: SakinaSpacing.lg),
          _ResultCard(result: result, money: _money),
          const SizedBox(height: SakinaSpacing.lg),
          Text(
            kZakatDisclaimerAr,
            style: SakinaType.caption.copyWith(color: palette.muted),
          ),
        ],
      ),
    );
  }

  void _recompute(String _) => setState(() {});
}

/// The answer, in the one strong card on the screen.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.money});

  final ZakatResult result;
  final String Function(double value) money;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final String note;
    if (!result.hasPrice) {
      note = 'اكتب سعر جرام الذهب عيار ٢٤ عشان النصاب يتحسب.';
    } else if (!result.hasWealth) {
      note = 'مفيش مال مسجّل.';
    } else if (!result.meetsNisab) {
      note = 'المال أقل من النصاب، فمفيش زكاة عليه.';
    } else {
      note = 'المال بلغ النصاب. الزكاة ٢٫٥٪ منه.';
    }
    return Container(
      padding: const EdgeInsets.all(SakinaSpacing.lg),
      decoration: BoxDecoration(
        color: palette.deepGreen,
        borderRadius: BorderRadius.circular(SakinaRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'الزكاة الواجبة',
            style: SakinaType.caption.copyWith(color: palette.mint),
          ),
          const SizedBox(height: SakinaSpacing.xs),
          Text(
            money(result.due),
            style: SakinaType.display.copyWith(color: palette.gold),
          ),
          const SizedBox(height: SakinaSpacing.md),
          _ResultRow(
            label: 'إجمالي المال',
            value: money(result.totalWealth),
            palette: palette,
          ),
          _ResultRow(
            label: 'بعد خصم الديون',
            value: money(result.netWealth),
            palette: palette,
          ),
          _ResultRow(
            label: 'النصاب',
            value: money(result.nisab),
            palette: palette,
          ),
          if (result.silverValue > 0)
            _ResultRow(
              label: 'قيمة الفضة',
              value: money(result.silverValue),
              palette: palette,
            ),
          const SizedBox(height: SakinaSpacing.sm),
          Text(
            note,
            style: SakinaType.body.copyWith(color: palette.mint),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final SakinaPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: SakinaType.body.copyWith(color: palette.mint),
              ),
            ),
            Text(
              value,
              style: SakinaType.clock.copyWith(color: palette.onDeepGreen),
            ),
          ],
        ),
      );
}

class _KaratRow<T> extends StatelessWidget {
  const _KaratRow({
    required this.label,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final void Function(T? item) onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: SakinaType.body.copyWith(color: palette.muted),
          ),
        ),
        DropdownButton<T>(
          value: value,
          underline: const SizedBox.shrink(),
          items: <DropdownMenuItem<T>>[
            for (final item in values)
              DropdownMenuItem<T>(
                value: item,
                child: Text(labelOf(item)),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({
    required this.label,
    required this.controller,
    required this.invalid,
    required this.onChanged,
    this.helper,
  });

  final String label;
  final TextEditingController controller;
  final bool invalid;
  final ValueChanged<String> onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: controller,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.rtl,
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
            border: const OutlineInputBorder(),
            errorText: invalid ? 'رقم غير صحيح' : null,
          ),
        ),
        if (helper != null && !invalid)
          Padding(
            padding: const EdgeInsets.only(top: SakinaSpacing.xs),
            child: Text(
              helper!,
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ),
      ],
    );
  }
}
