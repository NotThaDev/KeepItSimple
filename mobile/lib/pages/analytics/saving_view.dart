import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/analytics.dart';
import '../../models/category.dart';
import '../../theme.dart';
import '../../widgets/amount_chip.dart';
import '../../widgets/app_card.dart';
import '../../widgets/category_donut_card.dart';
import '../../widgets/empty_state.dart';
import 'calculations.dart';
import 'card_column.dart';
import 'category_badge.dart';
import 'chart.dart';
import 'heat.dart';
import 'stat_card.dart';
import 'thick_bar.dart';
import 'top_table.dart';

const _heatStops = [Color(0xFFCCFBF1), Color(0xFF99F6E4), Color(0xFF2DD4BF), Color(0xFF14B8A6), Color(0xFF0F766E)];

const _putAsideInfo =
    'If you transfer money into a savings account that already exists in the app, tag the outgoing amount as '
    'Transfer, not Savings. Tag the incoming amount as Savings.';

class SavingView extends StatelessWidget {
  const SavingView({super.key, required this.analytics, required this.categories, required this.month});

  final SavingAnalytics analytics;
  final Categories categories;
  final int month;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final currency = a.currency;
    return CardColumn(
      children: [
        AnalyticsStatCard(
          title: 'Leftover',
          icon: LucideIcons.wallet,
          value: formatAmount(a.leftOver, currency),
          description: 'Monthly leftover after expenses',
        ),
        AnalyticsStatCard(
          title: 'Put aside',
          icon: LucideIcons.piggyBank,
          value: formatAmount(a.totalMonthlySavings, currency),
          info: _putAsideInfo,
          delta: monthDelta(a.totalMonthlySavings, a.previousMonthSavings, currency),
          description: 'Same as last month',
        ),
        AnalyticsStatCard(
          title: 'Capture rate',
          icon: LucideIcons.percent,
          value: formatPercent(a.captureRate),
          description: 'Share of leftover tagged as savings',
        ),
        AnalyticsStatCard(
          title: 'Saving Rate',
          icon: LucideIcons.percent,
          value: formatPercent(a.savingsRate),
          description: 'Share of income saved this month',
        ),
        _BreakdownCard(a),
        _CashFlowCard(a),
        _MonthlyCard(a, month),
        _SavingsRateCard(a.monthlySavings, month),
        CategoryDonutCard(
          title: 'Savings by category',
          categories: [for (final e in a.savingsByCategory) (category: categories[e.categoryId], total: e.total)],
          currency: currency,
          centerLabel: 'Savings',
          icon: LucideIcons.piggyBank,
          emptyTitle: 'No savings yet',
          emptyDescription: 'Savings recorded this month will appear here by category.',
        ),
        TopTableCard<CategoryTotal>(
          title: 'Top savings this month',
          rows: [for (final entry in a.topSavings) if (entry.total != 0) entry],
          emptyTitle: 'No savings yet',
          emptyDescription: 'Your largest savings this month will be listed here.',
          columns: [
            rankColumn(),
            TopColumn(header: 'Category', width: 128, flex: true, cell: (e, _) => CategoryBadge(categories[e.categoryId])),
            TopColumn(header: 'Amount', width: 112, cell: (e, _) => amountCell(e.total, currency)),
          ],
        ),
      ],
    );
  }
}

/// Leftover and saved, in that order.
List<Color> _flowColors(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? const [Color(0xFF60A5FA), Color(0xFF14B8A6)]
    : const [Color(0xFF2563EB), Color(0xFF0F766E)];

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard(this.analytics);

  final SavingAnalytics analytics;

  static const _gap = 20.0;
  static const _minBar = 48.0;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final income = a.monthlyIncome;
    final untagged = moneyLeft(a.leftOver, a.totalMonthlySavings);
    final rows = [
      ('Income', income, income > 0 ? 100.0 : 0.0, dark ? 0xFF22C55E : 0xFF16A34A),
      ('Expenses', a.monthlyExpenses, percentOf(a.monthlyExpenses, income), dark ? 0xFFEF4444 : 0xFFDC2626),
      ('Leftover', a.leftOver, percentOf(a.leftOver, income), dark ? 0xFF60A5FA : 0xFF2563EB),
      ('Saved', a.totalMonthlySavings, percentOf(a.totalMonthlySavings, income), dark ? 0xFF14B8A6 : 0xFF0F766E),
      ('Untagged', untagged, percentOf(untagged, income), dark ? 0xFFF59E0B : 0xFFD97706),
    ];
    final labelStyle = appText(14, weight: FontWeight.w600, color: c.foreground);

    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width.ceilToDouble();
      painter.dispose();
      return width;
    }

    return AppCard(
      title: 'Leftover Break Down',
      icon: LucideIcons.wallet,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelWidth = rows.map((row) => widthOf(row.$1, labelStyle)).reduce(math.max);
          // 16 is the chip's horizontal padding.
          final amountWidth = math.min(
            rows.map((row) => widthOf(formatAmount(row.$2, a.currency), appText(14)) + 16).reduce(math.max),
            math.max(0.0, constraints.maxWidth - labelWidth - 2 * _gap - _minBar),
          );
          final lines = [
            for (final (label, amount, value, color) in rows)
              Row(
                children: [
                  SizedBox(width: labelWidth, child: Text(label, softWrap: false, style: labelStyle)),
                  const SizedBox(width: _gap),
                  Expanded(child: ThickBar(fraction: value / 100, height: 10, color: Color(color))),
                  const SizedBox(width: _gap),
                  SizedBox(
                    width: amountWidth,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: AmountChip(formatAmount(amount, a.currency)),
                    ),
                  ),
                ],
              ),
          ];
          return Column(
            spacing: 12,
            children: [...lines.take(2), Divider(height: 25, thickness: 1, color: c.border), ...lines.skip(2)],
          );
        },
      ),
    );
  }
}

class _CashFlowCard extends StatelessWidget {
  const _CashFlowCard(this.analytics);

  final SavingAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final colors = _flowColors(context);
    return AppCard(
      title: 'Leftover vs Saved',
      icon: LucideIcons.arrowLeftRight,
      child: a.leftOver == 0 && a.totalMonthlySavings == 0
          ? const EmptyWidgetState(
              title: 'No leftover yet',
              description: 'Leftover and savings this month will appear here.',
            )
          : AnalyticsBarChart(
              labels: const ['Leftover', 'Saved'],
              series: [
                (label: 'Leftover', color: colors[0], swatch: null),
                (label: 'Saved', color: colors[1], swatch: null),
              ],
              values: [
                [a.leftOver, null],
                [null, a.totalMonthlySavings],
              ],
              currency: a.currency,
              height: 200,
              maxBarWidth: 64,
              stacked: true,
              showTooltipLabel: false,
              showLegend: false,
            ),
    );
  }
}

class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard(this.analytics, this.month);

  final SavingAnalytics analytics;
  final int month;

  @override
  Widget build(BuildContext context) {
    final entries = analytics.monthlySavings;
    final colors = _flowColors(context);
    final values = [
      for (final entry in entries) <double?>[entry.leftover ?? 0, entry.saved ?? 0],
    ];
    return AppCard(
      title: 'Leftover vs Saved - 12 months',
      icon: LucideIcons.chartColumn,
      child: values.every((pair) => pair.every((value) => value == 0))
          ? const EmptyWidgetState(
              title: 'No leftover this year',
              description: 'Leftover and savings will be charted here by month.',
            )
          : AnalyticsBarChart(
              labels: [for (final entry in entries) monthLabel(entry.month)],
              series: [
                (label: 'Leftover', color: colors[0], swatch: const Color(0xFF60A5FA)),
                (label: 'Saved', color: colors[1], swatch: const Color(0xFF14B8A6)),
              ],
              values: values,
              currency: analytics.currency,
              height: 190,
              maxBarWidth: 28,
              radius: 0,
              selectedIndex: entries.indexWhere((entry) => entry.month == month),
            ),
    );
  }
}

class _SavingsRateCard extends StatelessWidget {
  const _SavingsRateCard(this.entries, this.month);

  final List<MonthlySaving> entries;
  final int month;

  @override
  Widget build(BuildContext context) {
    final style = appText(12, weight: FontWeight.w500, color: context.colors.mutedForeground);
    final maxRate = entries.fold(0.0, (max, entry) => math.max(max, entry.savingRate ?? 0));

    Widget cell(MonthlySaving entry) {
      final rate = entry.savingRate ?? 0;
      final label = monthLabel(entry.month);
      return Column(
        spacing: 6,
        children: [
          HeatCell(
            color: heatColor(rate, maxRate, _heatStops),
            isCurrent: entry.month == month,
            message: '$label · ${formatPercent(rate)}',
            height: 28,
          ),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, softWrap: false, style: style)),
        ],
      );
    }

    return AppCard(
      title: 'Savings rate - 12 months',
      icon: LucideIcons.layoutGrid,
      child: Column(
        spacing: 24,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Under 18px a cell would shrink its month below about 9px: use two rows.
              final perRow = (constraints.maxWidth - 11 * 6) / 12 >= 18 ? 12 : 6;
              return Column(
                spacing: 12,
                children: [
                  for (var start = 0; start < entries.length; start += perRow)
                    Row(
                      spacing: 6,
                      children: [
                        for (var i = start; i < start + perRow; i++)
                          Expanded(child: i < entries.length ? cell(entries[i]) : const SizedBox()),
                      ],
                    ),
                ],
              );
            },
          ),
          const HeatLegend(_heatStops),
        ],
      ),
    );
  }
}
