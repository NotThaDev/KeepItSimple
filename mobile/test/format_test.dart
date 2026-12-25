import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/category.dart';
import 'package:keepitsimple/format.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('formatAmount', () {
    test('adds symbol and two decimals', () {
      expect(formatAmount(12.5, 'EUR'), '€12.50');
      expect(formatAmount(12.5), '12.50');
    });

    test('groups thousands with commas', () {
      expect(formatAmount(1234.5, 'USD'), '\$1,234.50');
      expect(formatAmount(1234567.891), '1,234,567.89');
      expect(formatAmount(999), '999.00');
    });

    test('negative keeps the web order: symbol then minus', () {
      expect(formatAmount(-12, 'EUR'), '€-12.00');
      expect(formatAmount(-1234.5), '-1,234.50');
    });

    test('custom digits', () {
      expect(formatAmount(1500, 'JPY', 0), '¥1,500');
    });
  });

  test('currencySymbol matches Intl en-US', () {
    expect(currencySymbol('EUR'), '€');
    expect(currencySymbol('USD'), r'$');
    expect(currencySymbol('GBP'), '£');
    expect(currencySymbol('CAD'), 'CA\$');
    expect(currencySymbol('AUD'), 'A\$');
    expect(currencySymbol('CNY'), 'CN¥');
    expect(currencySymbol('CHF'), 'CHF');
    expect(currencySymbol('SEK'), 'SEK');
  });

  test('formatPercent rounds to whole percent', () {
    expect(formatPercent(0.256), '26%');
    expect(formatPercent(1), '100%');
    expect(formatPercent(-0.5), '-50%');
  });

  test('monthLabel', () {
    expect(monthLabel(1), 'Jan');
    expect(monthLabel(12), 'Dec');
    expect(monthLabel(13), '13');
  });

  test('categoryLabel splits camel case', () {
    expect(categoryLabel('RentalIncome'), 'Rental Income');
    expect(categoryLabel('Food'), 'Food');
  });

  test('categoryColor uses the web colour and falls back to grey', () {
    expect(categoryColor('Food'), const Color(0xFF4CAF50));
    expect(categoryColor('NotACategory'), const Color(0xFF9E9E9E));
  });
}
