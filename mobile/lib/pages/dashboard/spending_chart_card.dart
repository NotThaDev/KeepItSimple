import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/overview.dart';
import '../../theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';

typedef ChartPoints = ({List<FlSpot> thisMonth, List<FlSpot> lastMonth, double yMax, bool hasData});

/// Days without expenses have no point, so the line joins across them.
ChartPoints chartPoints(List<DailyExpense> days) {
  final thisMonth = [
    for (final d in days)
      if (d.thisMonth != 0) FlSpot(d.day.toDouble(), d.thisMonth.abs()),
  ];
  final lastMonth = [
    for (final d in days)
      if (d.lastMonth != 0) FlSpot(d.day.toDouble(), d.lastMonth.abs()),
  ];
  final top = [...thisMonth, ...lastMonth].fold<double>(0, (max, spot) => math.max(max, spot.y));
  return (
    thisMonth: thisMonth,
    lastMonth: lastMonth,
    yMax: math.max(1, (top * 1.1).ceilToDouble()),
    hasData: top > 0,
  );
}

/// Same ticks as the web chart (recharts): a round step, then yMax itself.
List<double> yTicks(double yMax) {
  // Drops float noise, so that 0.25 / 0.05 is 5 and not 5.000000000000001.
  double clean(double v) => double.parse(v.toStringAsFixed(9));
  final rough = yMax / 4;
  final digits = (math.log(rough) / math.ln10).floor() + 1;
  final base = math.pow(10, digits).toDouble();
  final scale = digits != 1 ? 0.05 : 0.1;
  final step = clean(clean(rough / base / scale).ceil() * scale * base);
  return [for (var i = 0; clean(i * step) < yMax; i++) clean(i * step), yMax];
}

/// The web chart's "monotone" curve (d3), as short segments: fl_chart's own curve can dip below the values.
/// The given points stay in the result, unchanged.
List<FlSpot> monotoneCurve(List<FlSpot> points) {
  final n = points.length;
  if (n < 3) return points;
  final widths = [for (var i = 0; i < n - 1; i++) points[i + 1].x - points[i].x];
  final slopes = [for (var i = 0; i < n - 1; i++) (points[i + 1].y - points[i].y) / widths[i]];
  final tangents = List.filled(n, 0.0);
  for (var i = 1; i < n - 1; i++) {
    final before = slopes[i - 1], after = slopes[i];
    final mean = (before * widths[i] + after * widths[i - 1]) / (widths[i - 1] + widths[i]);
    tangents[i] = (before.sign + after.sign) * [before.abs(), after.abs(), mean.abs() / 2].reduce(math.min);
  }
  tangents[0] = (3 * slopes.first - tangents[1]) / 2;
  tangents[n - 1] = (3 * slopes.last - tangents[n - 2]) / 2;

  const steps = 12;
  return [
    points.first,
    for (var i = 0; i < n - 1; i++) ...[
      for (var step = 1; step < steps; step++) _between(points[i], points[i + 1], tangents[i], tangents[i + 1], step / steps),
      points[i + 1],
    ],
  ];
}

/// Cubic Hermite interpolation at [t], from 0 to 1.
FlSpot _between(FlSpot a, FlSpot b, double tangentA, double tangentB, double t) {
  final width = b.x - a.x, u = 1 - t;
  final y = u * u * (1 + 2 * t) * a.y + t * t * (3 - 2 * t) * b.y + t * u * width * (u * tangentA - t * tangentB);
  return FlSpot(a.x + t * width, y);
}

Color thisMonthColor(double current, double previous, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  if (current.abs() > previous.abs()) return Color(dark ? 0xFFEF4444 : 0xFFDC2626);
  return Color(dark ? 0xFF22C55E : 0xFF16A34A);
}

class SpendingChartCard extends StatelessWidget {
  const SpendingChartCard({super.key, required this.overview, required this.currency});

  final Overview overview;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final points = chartPoints(overview.dailyComparison);
    final symbol = currencySymbol(currency);
    final lastColor = Color(brightness == Brightness.dark ? 0xFF94A3B8 : 0xFFCBD5E1);
    final thisColor = thisMonthColor(
      overview.monthlyTotalExpenses,
      overview.previousMonthTotalExpenses,
      brightness,
    );

    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(label, style: appText(12, color: c.foreground)),
      ],
    );

    return AppCard(
      title: 'Expenses trend',
      icon: LucideIcons.chartArea,
      child: !points.hasData
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 270),
              child: const EmptyWidgetState(
                title: 'No expenses yet',
                description: 'Your daily spending this month and last month will be charted here.',
              ),
            )
          : Semantics(
              container: true,
              excludeSemantics: true,
              label:
                  'Expenses trend: this month $symbol${overview.monthlyTotalExpenses.abs().toStringAsFixed(2)}, '
                  'last month $symbol${overview.previousMonthTotalExpenses.abs().toStringAsFixed(2)}',
              child: SizedBox(
                height: 270,
                child: Column(
                  children: [
                    Expanded(
                      child: _Chart(
                        points: points,
                        days: overview.dailyComparison.length,
                        symbol: symbol,
                        lastColor: lastColor,
                        thisColor: thisColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 16,
                      children: [legend(lastColor, 'Last month'), legend(thisColor, 'This month')],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Chart extends StatefulWidget {
  const _Chart({
    required this.points,
    required this.days,
    required this.symbol,
    required this.lastColor,
    required this.thisColor,
  });

  final ChartPoints points;
  final int days;
  final String symbol;
  final Color lastColor;
  final Color thisColor;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  double? _day;

  // The drawn line has extra points between the days, so the nearest day comes from the real ones.
  void _onTouch(FlTouchEvent event, LineTouchResponse? response) {
    final finger = response?.touchChartCoordinate.dx;
    double? day;
    if (event.isInterestedForInteractions && finger != null) {
      day = [...widget.points.lastMonth, ...widget.points.thisMonth]
          .map((spot) => spot.x)
          .reduce((a, b) => (a - finger).abs() <= (b - finger).abs() ? a : b);
    }
    if (day != _day) setState(() => _day = day);
  }

  LineChartBarData _bar(List<FlSpot> points, Color color, double topOpacity, double bottomOpacity) {
    final spots = monotoneCurve(points);
    return LineChartBarData(
      spots: spots,
      color: color,
      barWidth: 2,
      isStrokeJoinRound: true,
      dotData: FlDotData(show: spots.length == 1),
      showingIndicators: [
        for (final point in points)
          if (point.x == _day) spots.indexOf(point),
      ],
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.05, 0.95],
          colors: [color.withValues(alpha: topOpacity), color.withValues(alpha: bottomOpacity)],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scaler = MediaQuery.textScalerOf(context);
    final style = appText(12, color: c.mutedForeground);
    final yMax = widget.points.yMax;
    final ticks = yTicks(yMax);
    final days = math.max(2, widget.days);
    final bars = [
      _bar(widget.points.lastMonth, widget.lastColor, 0.35 * 0.18, 0.06 * 0.18),
      _bar(widget.points.thisMonth, widget.thisColor, 0.8 * 0.4, 0.1 * 0.4),
    ];
    final touched = [
      for (var i = 0; i < bars.length; i++)
        for (final j in bars[i].showingIndicators) LineBarSpot(bars[i], i, bars[i].spots[j]),
    ];

    final painter = TextPainter(
      text: TextSpan(text: '${widget.days}', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final labelWidth = painter.width.ceilToDouble() + 2;
    final labelHeight = painter.height.ceilToDouble();
    painter.dispose();

    return LayoutBuilder(
      builder: (context, constraints) {
        const left = 60.0;
        final top = labelHeight / 2;
        final width = constraints.maxWidth - left - labelWidth / 2;
        final height = constraints.maxHeight - top - labelHeight - 8;
        double yOf(double value) => top + (1 - value / yMax) * height;

        // Labels that would overlap the one below, or the top one, are left out.
        final yLabels = <double>[];
        for (final tick in ticks.take(ticks.length - 1)) {
          final clearBelow = yLabels.isEmpty || yOf(yLabels.last) - yOf(tick) >= labelHeight;
          if (clearBelow && yOf(tick) - yOf(yMax) >= labelHeight) yLabels.add(tick);
        }
        yLabels.add(yMax);

        var count = math.min(widget.days, 13);
        while (count > 2 && ((days - 1) ~/ (count - 1)) * width / (days - 1) < labelWidth + 2) {
          count--;
        }
        final xLabels = [
          for (var i = 0; i < count; i++) count == 1 ? 1 : 1 + (i * (days - 1) / (count - 1)).round(),
        ];

        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final tick in yLabels)
              Positioned(
                left: 0,
                width: left - 8,
                top: yOf(tick) - labelHeight / 2,
                height: labelHeight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    tick == tick.roundToDouble() ? tick.toStringAsFixed(0) : '$tick',
                    style: style,
                  ),
                ),
              ),
            for (final day in xLabels)
              Positioned(
                left: left + (day - 1) / (days - 1) * width - labelWidth / 2,
                width: labelWidth,
                bottom: 0,
                child: Text('$day', textAlign: TextAlign.center, softWrap: false, style: style),
              ),
            Positioned(
              left: left,
              top: top,
              width: width,
              height: height,
              child: LineChart(
                LineChartData(
                  minX: 1,
                  maxX: days.toDouble(),
                  minY: 0,
                  maxY: yMax,
                  titlesData: const FlTitlesData(show: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  // Grid lines are extra lines because the top tick is not a multiple of the step.
                  extraLinesData: ExtraLinesData(
                    extraLinesOnTop: false,
                    horizontalLines: [
                      for (final tick in ticks)
                        HorizontalLine(y: tick, color: c.border.withValues(alpha: c.border.a * 0.5), strokeWidth: 1),
                    ],
                  ),
                  lineBarsData: bars,
                  showingTooltipIndicators: [if (touched.isNotEmpty) ShowingTooltipIndicators(touched)],
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: false,
                    touchCallback: _onTouch,
                    touchSpotThreshold: double.infinity,
                    getTouchedSpotIndicator: (bar, indexes) => [
                      for (final _ in indexes)
                        TouchedSpotIndicatorData(
                          const FlLine(color: Colors.transparent),
                          FlDotData(
                            getDotPainter: (spot, percent, bar, index) =>
                                FlDotCirclePainter(radius: 4, color: bar.color!, strokeWidth: 0),
                          ),
                        ),
                    ],
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => c.background,
                      tooltipBorder: BorderSide(color: c.border),
                      tooltipBorderRadius: BorderRadius.circular(10),
                      tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      maxContentWidth: width,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItems: (spots) => [
                        for (final spot in spots)
                          LineTooltipItem(
                            spot.barIndex == 0 ? 'Last month ' : 'This month ',
                            style,
                            children: [
                              TextSpan(
                                text: '${spot.y.toStringAsFixed(2)}${widget.symbol}',
                                style: appText(12, weight: FontWeight.w500, color: c.foreground),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
