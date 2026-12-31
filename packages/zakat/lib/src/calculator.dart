/// The arithmetic of zakat on money, gold, silver and trade goods.
///
/// One rule decides everything here: the nisab is 85 grams of 24-karat
/// gold, valued at the price the person typed, and the due is 2.5% of what
/// is left after the debts that are due now. Nothing is fetched, and no
/// price is assumed: a missing price gives a nisab of zero, which the
/// screen reports as "write the price" instead of inventing one.
library;

/// The nisab in grams of 24-karat gold.
const double kZakatNisabGoldGrams = 85;

/// The rate: one fortieth.
const double kZakatRate = 0.025;

/// Gold karats the screen offers, with the fraction of pure gold in each.
enum GoldKarat {
  k24(24, '٢٤'),
  k22(22, '٢٢'),
  k21(21, '٢١'),
  k18(18, '١٨'),
  k14(14, '١٤');

  const GoldKarat(this.karat, this.labelAr);

  final int karat;
  final String labelAr;

  /// How much of the weight is gold: 21-karat is 21/24.
  double get purity => karat / 24;
}

/// Silver purity the screen offers. Silver is sold by purity, not by karat.
enum SilverPurity {
  s999(999, '٩٩٩'),
  s925(925, '٩٢٥'),
  s900(900, '٩٠٠');

  const SilverPurity(this.perThousand, this.labelAr);

  final int perThousand;
  final String labelAr;

  double get purity => perThousand / 1000;
}

/// What the person typed. Every field defaults to zero, so an empty form is
/// a valid form and the result says zero instead of an error.
final class ZakatInput {
  const ZakatInput({
    this.cash = 0,
    this.goldGrams = 0,
    this.goldKarat = GoldKarat.k21,
    this.goldPricePerGram = 0,
    this.silverGrams = 0,
    this.silverPurity = SilverPurity.s925,
    this.silverPricePerGram = 0,
    this.businessAssets = 0,
    this.debts = 0,
  });

  /// Cash in hand and in the bank.
  final double cash;

  final double goldGrams;
  final GoldKarat goldKarat;

  /// The price of one gram of 24-karat gold, typed by the person.
  final double goldPricePerGram;

  final double silverGrams;
  final SilverPurity silverPurity;

  /// The price of one gram of 999 silver, typed by the person.
  final double silverPricePerGram;

  /// Trade goods at their market value.
  final double businessAssets;

  /// Debts due now. Not a future instalment.
  final double debts;

  double get goldValue => goldGrams * goldKarat.purity * goldPricePerGram;

  double get silverValue =>
      silverGrams * silverPurity.purity * silverPricePerGram;

  /// Everything that is zakatable, before the debts.
  double get totalWealth => cash + goldValue + silverValue + businessAssets;

  /// What the nisab is worth at the price typed. Zero when no price was
  /// typed: the screen says so, and nothing is due.
  double get nisab => kZakatNisabGoldGrams * goldPricePerGram;
}

/// The answer, with each number kept so the screen can show its work.
final class ZakatResult {
  const ZakatResult({
    required this.input,
    required this.goldValue,
    required this.silverValue,
    required this.totalWealth,
    required this.netWealth,
    required this.nisab,
    required this.due,
  });

  final ZakatInput input;
  final double goldValue;
  final double silverValue;
  final double totalWealth;

  /// [totalWealth] minus the debts due now, never below zero.
  final double netWealth;

  final double nisab;

  /// 2.5% of [netWealth] when it reaches the nisab, otherwise zero.
  final double due;

  bool get hasPrice => input.goldPricePerGram > 0;

  bool get meetsNisab => hasPrice && netWealth >= nisab && netWealth > 0;

  bool get hasWealth => netWealth > 0;
}

/// The whole calculation. Pure: same input, same answer, no clock, no
/// network, no rounding surprises beyond the two decimals money is shown in.
ZakatResult calculateZakat(ZakatInput input) {
  final goldValue = input.goldValue;
  final silverValue = input.silverValue;
  final total = input.cash + goldValue + silverValue + input.businessAssets;
  final net = total - input.debts;
  final netWealth = net < 0 ? 0.0 : net;
  final nisab = input.nisab;
  final meets =
      input.goldPricePerGram > 0 && netWealth >= nisab && netWealth > 0;
  return ZakatResult(
    input: input,
    goldValue: goldValue,
    silverValue: silverValue,
    totalWealth: total,
    netWealth: netWealth,
    nisab: nisab,
    due: meets ? _round2(netWealth * kZakatRate) : 0,
  );
}

double _round2(double value) => (value * 100).round() / 100;

/// Arabic-Indic digits, local to the package.
String toArabicIndicZakat(String text) {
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

/// A money figure: thousands grouped, two decimals only when they carry
/// something, digits following [arabicDigits].
String formatMoney(double value, {bool arabicDigits = true}) {
  final rounded = _round2(value);
  final text = rounded.toStringAsFixed(2);
  final parts = text.split('.');
  final grouped = _groupThousands(parts[0], arabicDigits ? '٬' : ',');
  final shown = parts[1] == '00' ? grouped : '$grouped.${parts[1]}';
  return arabicDigits ? toArabicIndicZakat(shown) : shown;
}

String _groupThousands(String digits, String separator) {
  final negative = digits.startsWith('-');
  final body = negative ? digits.substring(1) : digits;
  final buffer = StringBuffer();
  for (var i = 0; i < body.length; i++) {
    if (i > 0 && (body.length - i) % 3 == 0) buffer.write(separator);
    buffer.write(body[i]);
  }
  return negative ? '-$buffer' : buffer.toString();
}

/// Reads what a person typed. Arabic-Indic digits and the Arabic decimal
/// separator are accepted, because a phone keyboard can produce them.
/// Anything that is not a number reads as null, and the field keeps the
/// text so the person can fix it.
double? parseAmount(String raw) {
  var text = raw.trim();
  if (text.isEmpty) return 0;
  text = toLatinDigits(text);
  text = text.replaceAll(',', '').replaceAll('٬', '');
  text = text.replaceAll('٫', '.').replaceAll(' ', '');
  final value = double.tryParse(text);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return value < 0 ? null : value;
}

/// Arabic-Indic digits to Latin ones.
String toLatinDigits(String text) {
  const indic = '٠١٢٣٤٥٦٧٨٩';
  const latin = '0123456789';
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final index = indic.indexOf(char);
    buffer.write(index == -1 ? char : latin[index]);
  }
  return buffer.toString();
}
