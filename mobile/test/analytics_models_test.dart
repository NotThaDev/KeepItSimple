import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';

const _pocket = {'id': 3, 'name': 'Main', 'balance': 120.5, 'currency': 'GBP', 'extra': true};
const _transaction = {
  'id': 7,
  'description': null,
  'amount': 45,
  'date': '2026-12-03T10:00:00Z',
  'categoryId': 3,
  'pocketId': 3,
  'tags': [],
};

void main() {
  test('income response, with unknown fields', () {
    final a = IncomeAnalytics.fromJson({
      'totalMonthlyIncome': 1000,
      'netMonthlyIncome': 800.5,
      'monthlyExpenses': 199.5,
      'previousMonthIncome': 900,
      'sixMonthAverageIncome': 950,
      'savingsRate': 0.1,
      'monthlyActiveIncome': 1000,
      'monthlyPassiveIncome': 0,
      'monthlyIncomeByCategory': [
        {'categoryId': 1, 'total': 1000},
      ],
      'twelveMonthIncomeTrend': [
        {
          'month': 1,
          'categoryIds': {'1': 1000},
        },
        {'month': 2, 'categoryIds': null},
        {'month': 3},
      ],
      'monthlyIncomePerPocket': [
        {'pocket': _pocket, 'total': 1000},
      ],
      'topMonthlyIncome': [_transaction],
      'somethingNew': 1,
    });
    expect(a.netMonthlyIncome, 800.5);
    expect(a.currency, 'GBP');
    expect(a.monthlyIncomeByCategory.single, (categoryId: 1, total: 1000.0));
    expect(a.twelveMonthIncomeTrend.first.amounts, {1: 1000.0});
    expect(a.twelveMonthIncomeTrend.last.amounts, isEmpty);
    expect(a.topMonthlyIncome.single.date, DateTime.utc(2026, 12, 3, 10).toLocal());
  });

  test('expense response', () {
    final a = ExpenseAnalytics.fromJson({
      'totalMonthlyExpenses': 200,
      'fixedExpenses': -50,
      'topExpenses': [
        {'date': '2026-12-01T00:00:00', 'categoryId': null},
      ],
      'expensePerDay': {'1': 10, '31': 2.5},
      'monthlySpendingPace': [
        {'day': 1, 'thisMonth': null, 'lastMonth': 4},
      ],
      'monthlySpendComparison': [
        {'month': 12, 'thisYear': null, 'lastYear': null},
      ],
      'expensePerPocket': [
        {'pocket': _pocket, 'total': -200},
      ],
    });
    expect(a.expensePerDay, {1: 10.0, 31: 2.5});
    expect(a.topExpenses.single.categoryId, isNull);
    expect(a.topExpenses.single.amount, 0);
    expect(a.monthlySpendingPace.single.thisMonth, isNull);
    expect(a.monthlySpendingPace.single.lastMonth, 4);
    expect(a.monthlySpendComparison.single.thisYear, isNull);
    expect(a.monthlySpendComparison.single.lastYear, 0);
    expect(a.dailyBurn, 0);
    expect(a.currency, 'GBP');
  });

  test('saving response', () {
    final a = SavingAnalytics.fromJson({
      'leftOver': -20,
      'currency': 'USD',
      'monthlySavings': [
        {'month': 1, 'leftover': null, 'saved': 5, 'savingRate': 0.2},
      ],
      'savingsByCategory': [
        {'categoryId': 10, 'total': 5},
      ],
      'topSavings': [
        {'categoryId': null, 'total': null},
      ],
    });
    expect(a.currency, 'USD');
    expect(a.monthlySavings.single.leftover, isNull);
    expect(a.monthlySavings.single.saved, 5);
    expect(a.topSavings.single, (categoryId: null, total: 0.0));
  });

  test('empty and null responses', () {
    final income = IncomeAnalytics.fromJson({'totalMonthlyIncome': null, 'topMonthlyIncome': null});
    final expense = ExpenseAnalytics.fromJson({});
    final saving = SavingAnalytics.fromJson({'currency': null});
    expect(income.totalMonthlyIncome, 0);
    expect(income.topMonthlyIncome, isEmpty);
    expect(income.currency, 'EUR');
    expect(expense.expensePerDay, isEmpty);
    expect(expense.currency, 'EUR');
    expect(saving.currency, 'EUR');
  });
}
