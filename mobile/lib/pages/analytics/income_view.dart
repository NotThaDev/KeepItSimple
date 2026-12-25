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
import '../../widgets/progress_bar.dart';
import 'calculations.dart';
import 'card_column.dart';
import 'chart.dart';
import 'pocket_list.dart';
import 'stat_card.dart';
import 'top_table.dart';

class IncomeView extends StatelessWidget {
  const IncomeView({super.key, required this.analytics, required this.categories, required this.month});

  final IncomeAnalytics analytics;
  final Categories categories;
  final int month;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final currency = a.currency;
    return CardColumn(
      children: [
        AnalyticsStatCard(
          title: 'This month',
          icon: LucideIcons.banknote,
          value: formatAmount(a.totalMonthlyIncome, currency),
          delta: monthDelta(a.totalMonthlyIncome, a.previousMonthIncome, currency),
          description: 'Same as last month',
        ),
        AnalyticsStatCard(
          title: 'Last month',
          icon: LucideIcons.calendarRange,
          value: formatAmount(a.previousMonthIncome, currency),
          description: 'Previous calendar month',
        ),
        AnalyticsStatCard(
          title: '6-month average',
          icon: LucideIcons.trendingUp,
          value: formatAmount(a.sixMonthAverageIncome, currency),
          description: 'Average monthly income',
        ),
        AnalyticsStatCard(
          title: 'Savings rate',
          icon: LucideIcons.percent,
          value: formatPercent(a.savingsRate),
          description: 'Share of income put aside this month',
        ),
        CategoryDonutCard(
          categories: [for (final e in a.monthlyIncomeByCategory) (category: categories[e.categoryId], total: e.total)],
          currency: currency,
          title: 'Income by category',
          centerLabel: 'Income',
          emptyTitle: 'No income yet',
          emptyDescription: 'Income recorded this month will appear here by category.',
          icon: LucideIcons.chartPie,
        ),
        _CashFlowCard(analytics: a),
        _TrendCard(analytics: a, categories: categories, month: month),
        PocketListCard(
          title: 'Income by pocket',
          pockets: a.monthlyIncomePerPocket,
          emptyTitle: 'No pockets to show',
          emptyDescription: 'Income per pocket this month will appear here.',
        ),
        _ActivePassiveCard(analytics: a, categories: categories),
        TopTransactionsCard(
          title: 'Top income this month',
          transactions: a.topMonthlyIncome,
          pockets: a.monthlyIncomePerPocket,
          categories: categories,
          currency: currency,
          emptyTitle: 'No income yet',
          emptyDescription: 'Your largest income this month will be listed here.',
        ),
      ],
    );
  }
}

class _CashFlowCard extends StatelessWidget {
  const _CashFlowCard({required this.analytics});

  final IncomeAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final a = analytics;
    final income = a.totalMonthlyIncome, expenses = a.monthlyExpenses, net = a.netMonthlyIncome;
    return AppCard(
      title: 'Monthly cash flow',
      icon: LucideIcons.arrowLeftRight,
      child: income == 0 && expenses == 0 && net == 0
          ? const EmptyWidgetState(
              title: 'No cash flow yet',
              description: 'Income and expenses this month will appear here.',
            )
          : AnalyticsBarChart(
              labels: const ['Income', 'Expenses', 'Net'],
              series: [
                (label: 'Income', color: Color(dark ? 0xFF22C55E : 0xFF16A34A), swatch: null),
                (label: 'Expenses', color: Color(dark ? 0xFFEF4444 : 0xFFDC2626), swatch: null),
                (label: 'Net', color: Color(dark ? 0xFF60A5FA : 0xFF2563EB), swatch: null),
              ],
              // One series per bar gives each its own colour.
              values: [
                [income, null, null],
                [null, expenses, null],
                [null, null, net],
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

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.analytics, required this.categories, required this.month});

  final IncomeAnalytics analytics;
  final Categories categories;
  final int month;

  @override
  Widget build(BuildContext context) {
    final trend = analytics.twelveMonthIncomeTrend;
    final ids = trendCategoryIds(trend);
    return AppCard(
      title: '12-month income trend',
      icon: LucideIcons.chartArea,
      child: ids.isEmpty
          ? const EmptyWidgetState(
              title: 'No income this year',
              description: 'Monthly income will be charted here once you record income.',
            )
          : AnalyticsBarChart(
              labels: [for (final entry in trend) monthLabel(entry.month)],
              series: [
                for (final id in ids) (label: categories[id].name, color: categories[id].color, swatch: null),
              ],
              values: [
                for (final entry in trend) [for (final id in ids) entry.amounts[id] ?? 0],
              ],
              currency: analytics.currency,
              height: 230,
              maxBarWidth: double.infinity,
              selectedIndex: trend.indexWhere((entry) => entry.month == month),
              stacked: true,
            ),
    );
  }
}

class _ActivePassiveCard extends StatelessWidget {
  const _ActivePassiveCard({required this.analytics, required this.categories});

  final IncomeAnalytics analytics;
  final Categories categories;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = analytics;

    Widget group(String title, double amount, List<String> keys, double gap) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                title,
                style: appText(14, weight: FontWeight.w600, color: c.foreground),
              ),
            ),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: AmountChip(formatAmount(amount, a.currency))),
          ],
        ),
        AppProgress(value: percentOf(amount, a.totalMonthlyIncome)),
        Text(keys.map((key) => categories.byKey(key)?.name ?? key).join(', '), style: appText(14, color: c.mutedForeground)),
      ],
    );

    return AppCard(
      title: 'Active vs Passive',
      icon: LucideIcons.activity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          group('Active', a.monthlyActiveIncome, activeIncomeKeys, 8),
          group('Passive', a.monthlyPassiveIncome, passiveIncomeKeys, 4),
        ],
      ),
    );
  }
}
