import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/analytics.dart';
import '../../models/category.dart';
import '../../theme.dart';
import '../../widgets/amount_chip.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pager.dart';
import 'calculations.dart';
import 'card_column.dart';
import 'chart.dart';
import 'expense_density.dart';
import 'pocket_list.dart';
import 'stat_card.dart';
import 'thick_bar.dart';
import 'top_table.dart';

class ExpenseView extends StatelessWidget {
  const ExpenseView({super.key, required this.analytics, required this.categories, required this.month, required this.now});

  final ExpenseAnalytics analytics;
  final Categories categories;
  final int month;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final currency = a.currency;
    return CardColumn(
      children: [
        AnalyticsStatCard(
          title: 'This month',
          icon: LucideIcons.banknote,
          value: formatAmount(a.totalMonthlyExpenses, currency),
          delta: monthDelta(a.totalMonthlyExpenses, a.previousMonthExpenses, currency, upIsGood: false),
          description: 'Same as last month',
        ),
        AnalyticsStatCard(
          title: 'Daily burn',
          icon: LucideIcons.flame,
          value: formatAmount(a.dailyBurn, currency),
          description: 'Average spent per day this month',
        ),
        AnalyticsStatCard(
          title: 'Month projection',
          icon: LucideIcons.calendarClock,
          value: formatAmount(a.monthProjection, currency),
          description: 'At the current daily pace',
        ),
        AnalyticsStatCard(
          title: 'Spending rate',
          icon: LucideIcons.percent,
          value: formatPercent(a.spendingRate),
          description: "Share of this month's income spent",
        ),
        _SpendingPace(a.monthlySpendingPace, currency),
        _IncomeCoverage(a),
        _CategoryList(a.expenseByCategory, categories, currency),
        _FixedExpenses(a),
        _MonthlySpend(a.monthlySpendComparison, currency, month),
        ExpenseDensityCard(expensePerDay: a.expensePerDay, currency: currency, month: month, now: now),
        PocketListCard(
          title: 'Expenses by pocket',
          pockets: a.expensePerPocket,
          emptyTitle: 'No pockets to show',
          emptyDescription: 'Expenses per pocket this month will appear here.',
        ),
        TopTransactionsCard(
          title: 'Top expenses this month',
          transactions: a.topExpenses,
          pockets: a.expensePerPocket,
          categories: categories,
          currency: currency,
          emptyTitle: 'No expenses yet',
          emptyDescription: 'Your largest expenses this month will be listed here.',
        ),
      ],
    );
  }
}

bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

class _SpendingPace extends StatelessWidget {
  const _SpendingPace(this.pace, this.currency);

  final List<DailyPace> pace;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final thisMonth = linearCumulative([for (final entry in pace) entry.thisMonth]);
    final lastMonth = linearCumulative([for (final entry in pace) entry.lastMonth]);
    final more = isSpendingMore(thisMonth, lastMonth);
    final swatch = Color(more ? 0xFFEF4444 : 0xFF22C55E);
    const lastSwatch = Color(0xFF94A3B8);

    return AppCard(
      title: 'Spending pace',
      icon: LucideIcons.chartLine,
      child: [...thisMonth, ...lastMonth].any((value) => (value ?? 0) > 0)
          ? AnalyticsLineChart(
              days: [for (final entry in pace) entry.day],
              xTicks: paceTicks(pace.isEmpty ? 31 : pace.last.day),
              series: [
                (
                  label: 'Last month',
                  color: dark ? lastSwatch : const Color(0xFFCBD5E1),
                  swatch: lastSwatch,
                  values: lastMonth,
                ),
                (
                  label: 'This month',
                  color: dark ? swatch : Color(more ? 0xFFDC2626 : 0xFF16A34A),
                  swatch: swatch,
                  values: thisMonth,
                ),
              ],
              currency: currency,
              height: 140,
              semanticsLabel: 'Spending pace, this month against last month',
            )
          : const EmptyWidgetState(
              title: 'No spending yet',
              description: 'Daily spending this month will be charted here.',
            ),
    );
  }
}

class _IncomeCoverage extends StatelessWidget {
  const _IncomeCoverage(this.analytics);

  final ExpenseAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = analytics;
    final currency = a.currency;
    final progress = math.min(a.spendingRate * 100, 100.0);
    final muted = appText(14, color: c.mutedForeground);

    Widget pair(Widget left, Widget right) =>
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 4, children: [left, right]);

    Widget box(String label, double rate) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.muted.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.foreground.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: appText(12, color: c.mutedForeground)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(formatPercent(rate), style: appText(18, weight: FontWeight.w600, color: c.foreground)),
            ),
          ],
        ),
      ),
    );

    return AppCard(
      title: 'Income coverage',
      icon: LucideIcons.wallet,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pair(
              Text(
                'Spent ${formatAmount(a.totalMonthlyExpenses, currency)}',
                style: appText(14, weight: FontWeight.w600, color: c.foreground),
              ),
              Text('Income ${formatAmount(a.monthlyIncome, currency)}', style: muted),
            ),
            const SizedBox(height: 12),
            ThickBar(fraction: progress / 100, height: 8, color: a.spendingRate > 1 ? c.bad : c.primary),
            const SizedBox(height: 8),
            pair(
              Text('${progress.ceil()}% Spent', style: muted),
              Text('${formatAmount(a.monthlyIncome - a.totalMonthlyExpenses, currency)} Available', style: muted),
            ),
            const SizedBox(height: 16),
            Row(
              spacing: 12,
              children: [
                box('At current pace', a.projectedSpendingRate),
                box('Last month', a.previousMonthSpendingRate),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList(this.totals, this.categories, this.currency);

  final List<CategoryTotal> totals;
  final Categories categories;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sorted = [
      for (final entry in totals)
        if (entry.total != 0) (categoryId: entry.categoryId, total: entry.total.abs()),
    ]..sort((a, b) => b.total.compareTo(a.total));
    final total = sorted.fold(0.0, (sum, entry) => sum + entry.total);

    return AppCard(
      title: 'Expenses by category',
      icon: LucideIcons.chartPie,
      child: sorted.isEmpty
          ? const EmptyWidgetState(
              title: 'No expenses yet',
              description: 'Expenses recorded this month will appear here by category.',
            )
          : PagedList<CategoryTotal>(
              items: sorted,
              pageSize: 4,
              itemBuilder: (context, entry) => Padding(
                // A gap above every row but the first of its page.
                padding: EdgeInsets.only(top: sorted.indexOf(entry) % 4 == 0 ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            categories[entry.categoryId].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appText(14, weight: FontWeight.w600, color: c.foreground),
                          ),
                        ),
                        Text(formatPercent(entry.total / total), style: appText(14, color: c.mutedForeground)),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 170),
                          child: AmountChip(formatAmount(entry.total, currency)),
                        ),
                      ],
                    ),
                    ThickBar(fraction: entry.total / total, height: 6, color: categories[entry.categoryId].color),
                  ],
                ),
              ),
            ),
    );
  }
}

class _FixedExpenses extends StatefulWidget {
  const _FixedExpenses(this.analytics);

  final ExpenseAnalytics analytics;

  @override
  State<_FixedExpenses> createState() => _FixedExpensesState();
}

class _FixedExpensesState extends State<_FixedExpenses> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = _isDark(context);
    final currency = widget.analytics.currency;
    final split = fixedSplit(widget.analytics.fixedExpenses, widget.analytics.totalMonthlyExpenses);
    final entries = [
      (name: 'Fixed', total: split.fixed, fill: Color(dark ? 0xFFEF4444 : 0xFFDC2626), swatch: const Color(0xFFEF4444)),
      (
        name: 'Variable',
        total: split.variable,
        fill: Color(dark ? 0xFF64748B : 0xFFCBD5E1),
        swatch: const Color(0xFF64748B),
      ),
    ].where((entry) => entry.total > 0).toList();
    final selected = entries.where((entry) => entry.name == _selected).firstOrNull;
    // A lone slice is a full ring: a gap or rounded ends would cut it.
    final single = entries.length == 1;

    Widget dot(Color color) => Container(
      width: 10,
      height: 10,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

    Widget line(Color color, String name, double total) => Row(
      children: [
        dot(color),
        Expanded(child: Text(name, style: appText(14, weight: FontWeight.w600, color: c.foreground))),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 170),
          child: AmountChip(formatAmount(total, currency)),
        ),
      ],
    );

    final donut = SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              centerSpaceRadius: 62,
              sectionsSpace: single ? 0 : 4,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  if (event is! FlTapUpEvent) return;
                  final index = response?.touchedSection?.touchedSectionIndex ?? -1;
                  final name = index < 0 || index >= entries.length ? null : entries.reversed.elementAt(index).name;
                  setState(() => _selected = name == _selected ? null : name);
                },
              ),
              // fl_chart goes clockwise and the web counterclockwise.
              sections: [
                for (final entry in entries.reversed)
                  PieChartSectionData(
                    value: entry.total,
                    color: entry.fill,
                    radius: 20,
                    cornerRadius: single ? 0 : 6,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatPercent(split.share), style: appText(20, weight: FontWeight.w700, color: c.foreground)),
                Text('Fixed', style: appText(12, color: c.mutedForeground)),
              ],
            ),
          ),
        ],
      ),
    );
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [for (final entry in entries) line(entry.swatch, entry.name, entry.total)],
    );

    return AppCard(
      title: 'Fixed vs variable',
      icon: LucideIcons.pin,
      child: entries.isEmpty
          ? const EmptyWidgetState(
              title: 'No expenses yet',
              description: 'Fixed and variable expenses this month will appear here.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final beside = 240 * MediaQuery.textScalerOf(context).scale(16) / 16;
                    return constraints.maxWidth >= 216 + beside
                        ? Row(spacing: 16, children: [donut, Expanded(child: legend)])
                        : Column(spacing: 12, children: [donut, legend]);
                  },
                ),
                // The web's hover tooltip: tap a slice to show it.
                if (selected != null)
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        dot(selected.fill),
                        Text(selected.name, style: appText(12, color: c.mutedForeground)),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            formatAmount(selected.total, currency),
                            style: appText(12, weight: FontWeight.w500, color: c.foreground),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _MonthlySpend extends StatelessWidget {
  const _MonthlySpend(this.entries, this.currency, this.month);

  final List<MonthlySpend> entries;
  final String currency;
  final int month;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final selected = entries.indexWhere((entry) => entry.month == month);
    return AppCard(
      title: 'Monthly spend',
      icon: LucideIcons.chartColumn,
      child: entries.any((entry) => (entry.thisYear ?? 0) > 0 || entry.lastYear > 0)
          ? AnalyticsBarChart(
              labels: [for (final entry in entries) monthLabel(entry.month)],
              series: [
                (label: 'Last year', color: Color(dark ? 0xFF64748B : 0xFF94A3B8), swatch: const Color(0xFF64748B)),
                (label: 'This year', color: Color(dark ? 0xFFEF4444 : 0xFFDC2626), swatch: const Color(0xFFEF4444)),
              ],
              values: [
                for (final entry in entries) [entry.lastYear, entry.thisYear],
              ],
              currency: currency,
              height: 230,
              maxBarWidth: 28,
              selectedIndex: selected < 0 ? null : selected,
            )
          : const EmptyWidgetState(
              title: 'No spending this year',
              description: 'Monthly spending will be compared here once you record expenses.',
            ),
    );
  }
}
