import 'package:fl_chart/fl_chart.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models/category.dart';
import '../theme.dart';
import 'amount_chip.dart';
import 'app_card.dart';
import 'empty_state.dart';

/// Phone-width expense donut. The category list is omitted on purpose: only the chart shows.
class CategoryDonutCard extends StatefulWidget {
  const CategoryDonutCard({
    super.key,
    required this.categories,
    required this.currency,
    this.title = 'Monthly Expenses',
    this.centerLabel = 'Expenses',
    this.emptyTitle = 'No expenses yet',
    this.emptyDescription =
        'Transactions recorded this month will appear here once you start tracking your expenses.',
    this.icon = LucideIcons.receiptText,
  });

  final List<({Category category, num total})> categories;
  final String currency;
  final String title;
  final String centerLabel;
  final String emptyTitle;
  final String emptyDescription;
  final IconData icon;

  @override
  State<CategoryDonutCard> createState() => _CategoryDonutCardState();
}

class _CategoryDonutCardState extends State<CategoryDonutCard> {
  int? _selected;

  void _onTouch(FlTouchEvent event, PieTouchResponse? response, int count) {
    if (event is! FlTapUpEvent) return;
    final section = response?.touchedSection?.touchedSectionIndex ?? -1;
    final index = count - 1 - section;
    setState(() => _selected = section < 0 || index == _selected ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entries = [
      for (final entry in widget.categories)
        if (entry.total != 0) (category: entry.category, total: entry.total.abs()),
    ]..sort((a, b) => b.total.compareTo(a.total));

    if (entries.isEmpty) {
      return AppCard(
        title: widget.title,
        icon: widget.icon,
        child: EmptyWidgetState(
          title: widget.emptyTitle,
          description: widget.emptyDescription,
        ),
      );
    }

    final total = entries.fold<num>(0, (sum, entry) => sum + entry.total);
    // Categories can change under the card: drop a selection that no longer exists.
    final selected = _selected != null && _selected! < entries.length ? _selected : null;

    return AppCard(
      title: widget.title,
      icon: widget.icon,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    centerSpaceRadius: 80,
                    sectionsSpace: 4,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) => _onTouch(event, response, entries.length),
                    ),
                    sections: [
                      // Reversed: the web chart runs counterclockwise, this one clockwise.
                      for (var i = entries.length - 1; i >= 0; i--)
                        PieChartSectionData(
                          value: entries[i].total.toDouble(),
                          color: entries[i].category.color,
                          cornerRadius: 6,
                          radius: i == selected ? 24 : 20,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatAmount(total, widget.currency, 0),
                          style: appText(30, weight: FontWeight.w700, color: c.foreground),
                        ),
                      ),
                      Text(
                        widget.centerLabel,
                        textAlign: TextAlign.center,
                        style: appText(14, color: c.mutedForeground),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 28,
            child: selected == null
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          entries[selected].category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(14, weight: FontWeight.w500, color: c.foreground),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AmountChip(formatAmount(entries[selected].total, widget.currency)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
