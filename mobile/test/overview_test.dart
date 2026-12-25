import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/overview.dart';
import 'package:keepitsimple/pages/dashboard/spending_chart_card.dart';
import 'package:keepitsimple/pages/dashboard/total_balance_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('parses ints, doubles and ignores unknown fields', () {
    final o = Overview.fromJson({
      'currentMonthTotalBalance': 100,
      'previousMonthTotalBalance': 50.5,
      'monthlyTotalExpenses': -10,
      'extra': true,
      'monthlyExpensesDailyComparison': [
        {'day': 1, 'thisMonth': -5, 'lastMonth': 2.5},
      ],
      'monthlyExpensesByCategory': [
        {'categoryId': 1, 'category': 'Food', 'total': -5},
        {'category': null, 'total': -1.5},
      ],
      'expensesPerPocket': [
        {
          'pocket': {'id': 1, 'name': 'A', 'balance': 100, 'currency': 'EUR', 'transactions': []},
          'total': 0,
        },
      ],
    });
    expect(o.currentMonthTotalBalance, 100.0);
    expect(o.previousMonthTotalBalance, 50.5);
    expect(o.previousMonthTotalExpenses, 0);
    expect(o.dailyComparison.single, (day: 1, thisMonth: -5.0, lastMonth: 2.5));
    expect(o.expensesByCategory.map((e) => e.category), ['Food', 'Other']);
    expect(o.pockets.single.balance, 100.0);
  });

  test('missing lists and numbers become empty and zero', () {
    final o = Overview.fromJson({'expensesPerPocket': null});
    expect(o.pockets, isEmpty);
    expect(o.dailyComparison, isEmpty);
    expect(o.expensesByCategory, isEmpty);
    expect(o.currentMonthTotalBalance, 0);
  });

  test('balance difference and percentage', () {
    expect(balanceDifference(10, 4), (up: true, amount: 6.0));
    expect(balanceDifference(4, 10), (up: false, amount: 6.0));
    expect(balanceDifference(4, 4), isNull);
    expect(pocketPercent(25, 200), '13');
    expect(pocketPercent(25, 0), '0');
  });

  test('points skip zeros and are positive', () {
    final p = chartPoints([
      (day: 1, thisMonth: 0, lastMonth: -850),
      (day: 2, thisMonth: -12, lastMonth: 0),
    ]);
    expect(p.thisMonth.map((s) => (s.x, s.y)), [(2.0, 12.0)]);
    expect(p.lastMonth.map((s) => (s.x, s.y)), [(1.0, 850.0)]);
    expect(p.yMax, 936);
    expect(p.hasData, isTrue);
    final none = chartPoints([(day: 1, thisMonth: 0, lastMonth: 0)]);
    expect(none.hasData, isFalse);
    expect(none.yMax, 1);
  });

  test('the curve matches recharts and never leaves the range of its two points', () {
    const points = [FlSpot(2, 850), FlSpot(3, 64.35), FlSpot(5, 12.5), FlSpot(8, 49.99), FlSpot(10, 320), FlSpot(12, 27.8)];
    final curve = monotoneCurve(points);
    expect(curve, containsAllInOrder(points));
    // Read from the path recharts draws for the same values.
    expect(curve.firstWhere((spot) => spot.x == 2.5).y, closeTo(319.6, 0.5));
    for (final spot in curve) {
      final after = points.indexWhere((p) => p.x >= spot.x);
      final a = points[after == 0 ? 0 : after - 1].y, b = points[after].y;
      expect(spot.y, inInclusiveRange((a < b ? a : b) - 1e-9, (a > b ? a : b) + 1e-9), reason: '$spot');
    }
    expect(monotoneCurve(const []), isEmpty);
    expect(monotoneCurve(const [FlSpot(4, 9)]), hasLength(1));
  });

  test('y ticks match recharts', () {
    expect(yTicks(936), [0, 250, 500, 750, 936]);
    expect(yTicks(1), [0, 0.25, 0.5, 0.75, 1]);
    expect(yTicks(100), [0, 25, 50, 75, 100]);
  });

  test('this month is red only when spending more', () {
    for (final (brightness, more, less) in [
      (Brightness.light, const Color(0xFFDC2626), const Color(0xFF16A34A)),
      (Brightness.dark, const Color(0xFFEF4444), const Color(0xFF22C55E)),
    ]) {
      expect(thisMonthColor(-20, -10, brightness), more);
      expect(thisMonthColor(-5, -10, brightness), less);
      expect(thisMonthColor(-10, -10, brightness), less);
    }
  });
}
