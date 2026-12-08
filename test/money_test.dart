import 'package:beatbook/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats rupees in lakh grouping and pesos in thousands', () {
    expect(formatMoney(12345650, Currency.inr), '₹1,23,456.50');
    expect(formatMoney(12345600, Currency.php), '₱123,456');
    expect(formatMoney(5, Currency.inr), '₹0.05');
    expect(formatMoney(-100000, Currency.inr), '-₹1,000');
  });

  test('parses typed prices into minor units', () {
    expect(parseMoney('24'), 2400);
    expect(parseMoney('24.5'), 2450);
    expect(parseMoney('₹1,250.75'), 125075);
    expect(parseMoney('0.05'), 5);
    for (final bad in ['', '-3', '2.345', '1.2.3', 'abc', '9999999999999']) {
      expect(parseMoney(bad), isNull, reason: bad);
    }
  });

  test('tax rates are basis points', () {
    expect(parseRateBp('18'), 1800);
    expect(parseRateBp('12.5%'), 1250);
    expect(parseRateBp('0.25'), 25);
    expect(parseRateBp('101'), isNull);
    expect(parseRateBp('x'), isNull);
    expect(formatRateBp(1800), '18%');
    expect(formatRateBp(1250), '12.5%');
    expect(formatRateBp(25), '0.25%');
  });

  test('tax rounds half-up to the paisa', () {
    expect(taxOn(10000, 1800), 1800);
    expect(taxOn(3250, 1800), 585); // 585.0
    expect(taxOn(1, 5000), 1); // 0.5 rounds up
    expect(taxOn(1, 4999), 0);
    expect(taxOn(0, 1800), 0);
  });

  test('plain amounts for CSV', () {
    expect(plainAmount(123405), '1234.05');
    expect(plainAmount(0), '0.00');
    expect(plainAmount(-150), '-1.50');
  });
}
