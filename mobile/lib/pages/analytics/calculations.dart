import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/analytics.dart';

// System category keys, for display only.
const activeIncomeKeys = ['Salary', 'Bonus', 'Freelance', 'Business'];
const passiveIncomeKeys = ['Interest', 'Dividends', 'RentalIncome'];

/// Ids with an amount in at least one month, in the web's order.
List<int> trendCategoryIds(List<MonthlyCategories> trend) => {
  for (final month in trend)
    for (final entry in month.amounts.entries)
      if (entry.value > 0) entry.key,
}.toList()..sort();

double percentOf(double value, double total) => total <= 0 ? 0 : (value / total * 100).clamp(0, 100).toDouble();

double moneyLeft(double leftOver, double saved) => math.max(0, leftOver - saved);

/// A straight line from day 1 to the last known total.
List<double?> linearCumulative(List<double?> values) {
  final last = values.lastIndexWhere((value) => value != null);
  return [
    for (var i = 0; i < values.length; i++)
      last < 0 || i > last ? null : values[last]! * (i + 1) / (last + 1),
  ];
}

/// Compares both paces on the last day this month has a value.
bool isSpendingMore(List<double?> thisPace, List<double?> lastPace) {
  final today = thisPace.lastIndexWhere((value) => value != null);
  if (today < 0) return false;
  return thisPace[today]! > (today < lastPace.length ? lastPace[today] ?? 0 : 0);
}

List<int> paceTicks(int lastDay) => [for (var i = 0; i < (lastDay - 1) ~/ 5; i++) 1 + i * 5, lastDay];

double axisMax(Iterable<double> values) =>
    values.isEmpty ? 1 : math.max(1.0, (values.reduce(math.max) * 1.1).ceilToDouble());

double axisMin(Iterable<double> values) =>
    values.isEmpty ? 0 : math.min(0.0, (values.reduce(math.min) * 1.1).floorToDouble());

// The web uses decimal arithmetic: drop the binary noise.
double _round(double value) => double.parse(value.toStringAsPrecision(10));

/// recharts getTickValuesFixedDomain with 5 ticks: nice steps from [min], then [max] itself.
List<double> axisTicks(double min, double max) {
  if (max <= min) return [min];
  final rough = (max - min) / 4;
  final digits = int.parse(rough.toStringAsExponential().split('e').last) + 1;
  final magnitude = math.pow(10, digits).toDouble();
  final scale = digits != 1 ? 0.05 : 0.1;
  final step = _round(_round(rough / magnitude / scale).ceil() * scale * magnitude);
  return [
    for (var i = 0; _round(min + i * step) < max; i++) _round(min + i * step),
    max,
  ];
}

/// A number as JavaScript prints it: no trailing ".0", no thousands separator.
String tickText(double value) => value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

({double fixed, double variable, double share}) fixedSplit(double fixedExpenses, double totalMonthlyExpenses) {
  final fixed = fixedExpenses.abs();
  final variable = math.max(0.0, totalMonthlyExpenses - fixed);
  final total = fixed + variable;
  return (fixed: fixed, variable: variable, share: total == 0 ? 0 : fixed / total);
}

double heatIntensity(double value, double max) =>
    value <= 0 || max <= 0 ? 0 : math.log(1 + value) / math.log(1 + max);

Color heatColor(double value, double max, List<Color> stops) {
  final last = stops.length - 1;
  final scaled = heatIntensity(value, max) * last;
  final index = math.min(last - 1, scaled.floor());
  final t = scaled - index;
  int mix(double from, double to) => ((from + (to - from) * t) * 255).round();
  final from = stops[index];
  final to = stops[index + 1];
  return Color.fromARGB(255, mix(from.r, to.r), mix(from.g, to.g), mix(from.b, to.b));
}

/// Weeks of a month, Monday first; null pads the first and last week.
List<List<int?>> monthWeeks(int year, int month) {
  final days = DateTime(year, month + 1, 0).day;
  final offset = DateTime(year, month).weekday - 1;
  final cells = (offset + days + 6) ~/ 7 * 7;
  return [
    for (var start = 0; start < cells; start += 7)
      [for (var i = start - offset; i < start - offset + 7; i++) i < 0 || i >= days ? null : i + 1],
  ];
}

double maxAbs(Iterable<double> values) => values.fold(0, (max, value) => math.max(max, value.abs()));
