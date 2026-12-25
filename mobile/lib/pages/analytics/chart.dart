import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../theme.dart';
import 'calculations.dart';

/// [swatch] overrides [color] for the tooltip dot.
typedef ChartSeries = ({String label, Color color, Color? swatch});
typedef LineSeries = ({String label, Color color, Color? swatch, List<double?> values});

typedef _XLabel = ({double center, String text, bool selected});
typedef _Row = ({Color color, String label, double value});

const _barGap = 4.0;

TextStyle _axisStyle(AppColors c, {bool selected = false}) => appText(
  12,
  weight: selected ? FontWeight.w700 : FontWeight.w400,
  color: selected ? c.foreground : c.mutedForeground,
);

Size _measure(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final size = painter.size;
  painter.dispose();
  return Size(size.width.ceilToDouble(), size.height.ceilToDouble());
}

/// Axis labels, grid lines and legend around a plot that draws only its marks.
class ChartFrame extends StatelessWidget {
  const ChartFrame({
    super.key,
    required this.height,
    required this.ticks,
    required this.xLabels,
    required this.plot,
    this.legend = const [],
    this.rightInset = 0,
  });

  /// Height of the plot area only.
  final double height;

  /// Ascending; the first and last are the ends of the axis.
  final List<double> ticks;
  final List<({double center, String text, bool selected})> Function(double plotWidth) xLabels;
  final Widget Function(double plotWidth) plot;
  final List<({String label, Color color})> legend;
  final double rightInset;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sizes = [for (final tick in ticks) _measure(context, tickText(tick), _axisStyle(c))];
    final labelHeight = sizes.first.height;
    final yWidth = sizes.map((size) => size.width).reduce(math.max);
    final gutter = yWidth + 8;
    final top = labelHeight / 2;
    final min = ticks.first;
    final span = ticks.last - min;
    double y(double value) => top + (span == 0 ? height : height * (1 - (value - min) / span));

    // From the top down, so the top label always stays.
    final shown = <double>[];
    for (final tick in ticks.reversed) {
      if (shown.isEmpty || y(tick) - y(shown.last) >= labelHeight) shown.add(tick);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(0.0, constraints.maxWidth - gutter - rightInset);
            return SizedBox(
              height: top + height + 8 + labelHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final tick in shown)
                    Positioned(
                      left: gutter,
                      width: width,
                      top: y(tick) - 0.5,
                      height: 1,
                      child: ColoredBox(color: c.border.withValues(alpha: c.border.a * 0.5)),
                    ),
                  for (final tick in shown)
                    Positioned(
                      left: 0,
                      width: yWidth,
                      top: y(tick) - labelHeight / 2,
                      child: Text(tickText(tick), textAlign: TextAlign.right, softWrap: false, style: _axisStyle(c)),
                    ),
                  for (final label in xLabels(width))
                    _xLabel(context, label, gutter, width + rightInset, top + height + 8),
                  Positioned(left: gutter, width: width, top: top, height: height, child: plot(width)),
                ],
              ),
            );
          },
        ),
        if (legend.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 4,
              children: [
                for (final item in legend)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: item.color, borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(width: 6),
                      Flexible(child: Text(item.label, style: appText(12, color: c.foreground))),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _xLabel(BuildContext context, _XLabel label, double gutter, double right, double top) {
    final style = _axisStyle(context.colors, selected: label.selected);
    final width = _measure(context, label.text, style).width;
    // Centred on its point, but never past the card's content.
    final left = math.max(0.0, math.min(gutter + label.center - width / 2, gutter + right - width));
    return Positioned(left: left, top: top, child: Text(label.text, softWrap: false, style: style));
  }
}

/// Keeps the tooltip card over its point and inside the plot.
class _Tooltip extends StatelessWidget {
  const _Tooltip({required this.center, this.label, required this.rows, required this.currency});

  final double center;
  final String? label;
  final List<_Row> rows;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomSingleChildLayout(
          delegate: _TooltipLayout(center),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null)
                    Text(label!, style: appText(12, weight: FontWeight.w500, color: c.foreground)),
                  for (final row in rows)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: row.color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(row.label, style: appText(12, color: c.mutedForeground)),
                        const SizedBox(width: 10),
                        Text(
                          formatAmount(row.value, currency),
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
    );
  }
}

class _TooltipLayout extends SingleChildLayoutDelegate {
  const _TooltipLayout(this.center);

  final double center;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(math.max(0, math.min(center - childSize.width / 2, size.width - childSize.width)), 0);

  @override
  bool shouldRelayout(_TooltipLayout old) => old.center != center;
}

class AnalyticsBarChart extends StatefulWidget {
  const AnalyticsBarChart({
    super.key,
    required this.labels,
    required this.series,
    required this.values,
    required this.currency,
    required this.height,
    required this.maxBarWidth,
    this.selectedIndex,
    this.stacked = false,
    this.radius = 4,
    this.showTooltipLabel = true,
    this.showLegend = true,
  });

  /// One per group.
  final List<String> labels;
  final List<ChartSeries> series;

  /// values[group][series]
  final List<List<double?>> values;
  final String currency;
  final double height;
  final double maxBarWidth;
  final int? selectedIndex;
  final bool stacked;
  final double radius;
  final bool showTooltipLabel;
  final bool showLegend;

  @override
  State<AnalyticsBarChart> createState() => _AnalyticsBarChartState();
}

class _AnalyticsBarChartState extends State<AnalyticsBarChart> {
  int? _tapped;

  List<_Row> _rows(int group) => [
    for (var i = 0; i < widget.series.length; i++)
      if (widget.values[group][i] case final value?)
        (color: widget.series[i].swatch ?? widget.series[i].color, label: widget.series[i].label, value: value),
  ];

  void _toggle(int group) => setState(() => _tapped = _tapped == group ? null : group);

  double _sum(int group, {required bool positive}) => widget.values[group]
      .whereType<double>()
      .where((value) => value > 0 == positive)
      .fold(0, (sum, value) => sum + value);

  BorderRadius _corners(double low, double high) {
    final radius = Radius.circular(widget.radius);
    return BorderRadius.vertical(top: high > 0 ? radius : Radius.zero, bottom: low < 0 ? radius : Radius.zero);
  }

  BarChartData _data(double width, double min, double max) {
    final groups = widget.values.length;
    final slots = widget.stacked ? 1 : widget.series.length;
    final band = width / groups;
    // As recharts: 10% of the band free on each side, a capped bar stays centred in its slot.
    var gap = _barGap;
    var slot = (band * 0.8 - (slots - 1) * gap) / slots;
    if (slot <= 0) {
      gap = 0;
      slot = band * 0.8 / slots;
    }
    final bar = math.min(widget.maxBarWidth, slot);

    Color colorOf(int group, int series) {
      final selected = widget.selectedIndex;
      final color = widget.series[series].color;
      return selected == null || selected == group ? color : color.withValues(alpha: color.a * 0.45);
    }

    BarChartRodData rod(int group, int series) {
      final value = widget.values[group][series] ?? 0;
      return BarChartRodData(
        toY: value,
        width: bar,
        color: colorOf(group, series),
        borderRadius: _corners(value, value),
      );
    }

    BarChartRodData stack(int group) {
      final low = _sum(group, positive: false);
      final high = _sum(group, positive: true);
      var below = 0.0;
      var above = 0.0;
      final items = <BarChartRodStackItem>[];
      for (var i = 0; i < widget.series.length; i++) {
        final value = widget.values[group][i] ?? 0;
        if (value > 0) {
          items.add(BarChartRodStackItem(above, above += value, colorOf(group, i)));
        } else if (value < 0) {
          items.add(BarChartRodStackItem(below + value, below, colorOf(group, i)));
          below += value;
        }
      }
      return BarChartRodData(
        fromY: low,
        toY: high,
        width: bar,
        color: Colors.transparent,
        rodStackItems: items,
        borderRadius: _corners(low, high),
      );
    }

    return BarChartData(
      minY: min,
      maxY: max,
      alignment: BarChartAlignment.spaceAround,
      barTouchData: const BarTouchData(enabled: false),
      titlesData: const FlTitlesData(show: false),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      barGroups: [
        for (var group = 0; group < groups; group++)
          BarChartGroupData(
            x: group,
            barsSpace: slot - bar + gap,
            barRods: widget.stacked ? [stack(group)] : [for (var i = 0; i < slots; i++) rod(group, i)],
          ),
      ],
    );
  }

  List<_XLabel> _xLabels(BuildContext context, double width) {
    final c = context.colors;
    final count = widget.labels.length;
    final band = width / count;
    final widest = widget.labels
        .map((label) => _measure(context, label, _axisStyle(c, selected: widget.selectedIndex != null)).width)
        .reduce(math.max);
    final step = band <= 0 ? count : math.max(1, ((widest + 4) / band).ceil());
    final anchor = widget.selectedIndex ?? count - 1;
    return [
      for (var i = 0; i < count; i++)
        if ((i - anchor) % step == 0)
          (center: (i + 0.5) * band, text: widget.labels[i], selected: i == widget.selectedIndex),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.labels.length;
    if (count == 0) return SizedBox(height: widget.height);
    final extremes = [
      for (var group = 0; group < count; group++)
        if (widget.stacked) ...[
          _sum(group, positive: true),
          _sum(group, positive: false),
        ] else
          ...widget.values[group].whereType<double>(),
    ];
    final min = axisMin(extremes);
    final max = axisMax(extremes);
    final tapped = _tapped != null && _tapped! < count && _rows(_tapped!).isNotEmpty ? _tapped : null;

    return ChartFrame(
      height: widget.height,
      ticks: axisTicks(min, max),
      xLabels: (width) => _xLabels(context, width),
      legend: [
        if (widget.showLegend)
          for (final series in widget.series) (label: series.label, color: series.color),
      ],
      plot: (width) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: BarChart(_data(width, min, max))),
          Positioned.fill(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var group = 0; group < count; group++)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: '${widget.labels[group]}: ${[
                        for (final row in _rows(group)) '${row.label} ${formatAmount(row.value, widget.currency)}',
                      ].join(', ')}',
                      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _toggle(group)),
                    ),
                  ),
              ],
            ),
          ),
          if (tapped != null)
            _Tooltip(
              center: (tapped + 0.5) * width / count,
              label: widget.showTooltipLabel ? widget.labels[tapped] : null,
              rows: _rows(tapped),
              currency: widget.currency,
            ),
        ],
      ),
    );
  }
}

class AnalyticsLineChart extends StatefulWidget {
  const AnalyticsLineChart({
    super.key,
    required this.days,
    required this.xTicks,
    required this.series,
    required this.currency,
    required this.height,
    required this.semanticsLabel,
  });

  /// The x value of each point.
  final List<int> days;

  /// The days that get a label.
  final List<int> xTicks;

  /// Drawn in order; each has one value per day, null is not drawn.
  final List<LineSeries> series;
  final String currency;
  final double height;
  final String semanticsLabel;

  @override
  State<AnalyticsLineChart> createState() => _AnalyticsLineChartState();
}

class _AnalyticsLineChartState extends State<AnalyticsLineChart> {
  int? _tapped;

  List<_Row> _rows(int point) => [
    for (final series in widget.series)
      if (series.values[point] case final value?)
        (color: series.swatch ?? series.color, label: series.label, value: value),
  ];

  @override
  Widget build(BuildContext context) {
    final count = widget.days.length;
    if (count == 0) return SizedBox(height: widget.height);
    final all = [for (final series in widget.series) ...series.values.whereType<double>()];
    final min = axisMin(all);
    final max = axisMax(all);
    final last = math.max(1, count - 1);
    final tapped = _tapped != null && _tapped! < count && _rows(_tapped!).isNotEmpty ? _tapped : null;

    return ChartFrame(
      height: widget.height,
      ticks: axisTicks(min, max),
      rightInset: 12,
      xLabels: (width) => [
        for (var i = 0; i < count; i++)
          if (widget.xTicks.contains(widget.days[i]))
            (center: i * width / last, text: '${widget.days[i]}', selected: false),
      ],
      legend: [
        for (final series in widget.series) (label: series.label, color: series.color),
      ],
      plot: (width) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: last.toDouble(),
                minY: min,
                maxY: max,
                lineTouchData: const LineTouchData(enabled: false),
                titlesData: const FlTitlesData(show: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  for (final series in widget.series)
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < count; i++)
                          series.values[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), series.values[i]!),
                      ],
                      color: series.color,
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                    ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: Semantics(
              container: true,
              label: widget.semanticsLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final point = (details.localPosition.dx / width * last).round().clamp(0, count - 1);
                  setState(() => _tapped = _tapped == point ? null : point);
                },
              ),
            ),
          ),
          if (tapped != null)
            _Tooltip(
              center: tapped * width / last,
              rows: _rows(tapped),
              currency: widget.currency,
            ),
        ],
      ),
    );
  }
}
