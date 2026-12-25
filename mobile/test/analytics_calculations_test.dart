import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';
import 'package:keepitsimple/pages/analytics/calculations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('trend category ids: zero amounts left out, numeric order', () {
    final trend = [
      const MonthlyCategories(month: 1, amounts: {10: 1, 3: 0}),
      const MonthlyCategories(month: 2, amounts: {2: 5, 10: 0}),
    ];
    expect(trendCategoryIds(trend), [2, 10]);
    expect(trendCategoryIds([]), isEmpty);
  });

  test('percentOf and moneyLeft', () {
    expect(percentOf(50, 200), 25);
    expect(percentOf(300, 200), 100);
    expect(percentOf(-1, 200), 0);
    expect(percentOf(10, 0), 0);
    expect(percentOf(10, -5), 0);
    expect(moneyLeft(100, 30), 70);
    expect(moneyLeft(10, 30), 0);
  });

  test('linear pace', () {
    expect(linearCumulative([null, 5, 30, null]), [10, 20, 30, null]);
    expect(linearCumulative([null, null]), [null, null]);
    expect(linearCumulative([]), isEmpty);
    expect(isSpendingMore([10, 20, null], [5, 19, 100]), isTrue);
    expect(isSpendingMore([10, 20, null], [50, 20, 0]), isFalse);
    expect(isSpendingMore([10], [null]), isTrue);
    expect(isSpendingMore([null], [1]), isFalse);
    expect(isSpendingMore([], []), isFalse);
  });

  test('pace ticks', () {
    expect(paceTicks(28), [1, 6, 11, 16, 21, 28]);
    expect(paceTicks(30), [1, 6, 11, 16, 21, 30]);
    expect(paceTicks(31), [1, 6, 11, 16, 21, 26, 31]);
    expect(paceTicks(1), [1]);
  });

  test('axis bounds', () {
    expect(axisMax([]), 1);
    expect(axisMin([]), 0);
    expect(axisMax([0, 0]), 1);
    expect(axisMax([100]), 111); // 100 * 1.1 is 110.00000000000001, as on the web
    expect(axisMax([-50]), 1);
    expect(axisMin([5]), 0);
    expect(axisMin([-300, 20]), -330);
    expect(axisMin([-5, 20]), -6);
  });

  test('axis ticks match recharts', () {
    // Printed by recharts 3.10.1 getTickValuesFixedDomain(domain, 5, true).
    expect(axisTicks(0, 1101), [0, 300, 600, 900, 1101]);
    expect(axisTicks(0, 1), [0, 0.25, 0.5, 0.75, 1]);
    expect(axisTicks(-331, 1101), [-331, 69, 469, 869, 1101]);
    expect(axisTicks(-550, 1), [-550, -400, -250, -100, 1]);
    expect(axisTicks(0, 3), [0, 0.75, 1.5, 2.25, 3]);
    expect(axisTicks(0, 9), [0, 3, 6, 9]);
    expect(axisTicks(0, 1234567), [0, 350000, 700000, 1050000, 1234567]);
    expect(axisTicks(0, 0), [0]);
    expect(tickText(27.5), '27.5');
    expect(tickText(1100), '1100');
    expect(tickText(-0.5), '-0.5');
  });

  test('fixed split', () {
    expect(fixedSplit(-25, 100), (fixed: 25.0, variable: 75.0, share: 0.25));
    expect(fixedSplit(50, 20), (fixed: 50.0, variable: 0.0, share: 1.0));
    expect(fixedSplit(0, 0), (fixed: 0.0, variable: 0.0, share: 0.0));
  });

  test('heat colour', () {
    const stops = [Color(0xFF000000), Color(0xFF646464), Color(0xFFFFFFFF)];
    expect(heatIntensity(0, 10), 0);
    expect(heatIntensity(5, 0), 0);
    expect(heatIntensity(-1, 10), 0);
    expect(heatIntensity(10, 10), 1);
    expect(heatColor(0, 10, stops), stops.first);
    expect(heatColor(10, 10, stops), stops.last);
    // Intensity 0.5 is exactly the middle stop.
    expect(heatColor(2, 8, stops), stops[1]);
  });

  test('month weeks', () {
    final february = monthWeeks(2027, 2);
    expect(february, hasLength(4));
    expect(february.first, [1, 2, 3, 4, 5, 6, 7]);
    expect(february.last.last, 28);
    final april = monthWeeks(2026, 4);
    expect(april.first, [null, null, 1, 2, 3, 4, 5]);
    expect(april.last, [27, 28, 29, 30, null, null, null]);
    final march = monthWeeks(2026, 3); // starts on Sunday, 31 days
    expect(march, hasLength(6));
    expect(march.first, [null, null, null, null, null, null, 1]);
    expect(march.last, [30, 31, null, null, null, null, null]);
  });

  test('maxAbs', () {
    expect(maxAbs([]), 0);
    expect(maxAbs([-9, 3]), 9);
  });
}
