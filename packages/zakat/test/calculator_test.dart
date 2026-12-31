import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_zakat/sakina_zakat.dart';

void main() {
  test('the nisab is 85 grams of 24-karat gold at the price typed', () {
    final result = calculateZakat(const ZakatInput(goldPricePerGram: 6000));
    expect(result.nisab, 510000);
    expect(result.hasPrice, isTrue);
  });

  test('below the nisab nothing is due', () {
    final result = calculateZakat(
      const ZakatInput(cash: 100000, goldPricePerGram: 6000),
    );
    expect(result.netWealth, 100000);
    expect(result.meetsNisab, isFalse);
    expect(result.due, 0);
  });

  test('at the nisab 2.5% is due', () {
    final result = calculateZakat(
      const ZakatInput(cash: 510000, goldPricePerGram: 6000),
    );
    expect(result.meetsNisab, isTrue);
    expect(result.due, 12750);
  });

  test('debts due now are deducted before the nisab is tested', () {
    final result = calculateZakat(
      const ZakatInput(cash: 600000, debts: 200000, goldPricePerGram: 6000),
    );
    expect(result.netWealth, 400000);
    expect(result.meetsNisab, isFalse);
    expect(result.due, 0);
  });

  test('debts larger than the wealth give zero, never a negative', () {
    final result = calculateZakat(
      const ZakatInput(cash: 10000, debts: 50000, goldPricePerGram: 6000),
    );
    expect(result.netWealth, 0);
    expect(result.due, 0);
  });

  test('gold is valued by its karat', () {
    final result = calculateZakat(
      const ZakatInput(
        goldGrams: 100,
        goldKarat: GoldKarat.k21,
        goldPricePerGram: 6000,
      ),
    );
    expect(result.goldValue, 525000);
  });

  test('silver is valued by its purity', () {
    final result = calculateZakat(
      const ZakatInput(
        silverGrams: 500,
        silverPurity: SilverPurity.s925,
        silverPricePerGram: 40,
      ),
    );
    expect(result.silverValue, 18500);
  });

  test('without a gold price there is no nisab and nothing is due', () {
    final result = calculateZakat(const ZakatInput(cash: 1000000));
    expect(result.nisab, 0);
    expect(result.hasPrice, isFalse);
    expect(result.meetsNisab, isFalse);
    expect(result.due, 0);
  });

  test('trade goods count as wealth', () {
    final result = calculateZakat(
      const ZakatInput(businessAssets: 400000, goldPricePerGram: 6000),
    );
    expect(result.totalWealth, 400000);
    expect(result.meetsNisab, isFalse);
  });

  test('what a person types is read the way a phone writes it', () {
    expect(parseAmount('١٢٣٤'), 1234);
    expect(parseAmount('1,234.5'), 1234.5);
    expect(parseAmount(''), 0);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount('-5'), isNull);
    expect(parseAmount('1٫5'), 1.5);
  });

  test('money is shown grouped, with decimals only when they carry', () {
    expect(formatMoney(12750, arabicDigits: false), '12,750');
    expect(formatMoney(1234567.5, arabicDigits: false), '1,234,567.50');
    expect(formatMoney(1234.5, arabicDigits: true), '١٬٢٣٤.٥٠');
  });
}
