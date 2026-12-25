import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../theme.dart';
import '../../widgets/app_card.dart';
import 'calculations.dart';
import 'heat.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _stops = [Color(0xFFFEE2E2), Color(0xFFFECACA), Color(0xFFF87171), Color(0xFFDC2626), Color(0xFF7F1D1D)];
const _cellWidth = 65.0;
const _cellHeight = 20.0;
const _gap = 6.0;

class ExpenseDensityCard extends StatelessWidget {
  const ExpenseDensityCard({
    super.key,
    required this.expensePerDay,
    required this.currency,
    required this.month,
    required this.now,
  });

  final Map<int, double> expensePerDay;
  final String currency;
  final int month;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final weeks = monthWeeks(now.year, month);
    final max = maxAbs(expensePerDay.values);
    final style = appText(10, weight: FontWeight.w500, color: context.colors.mutedForeground);
    // Room for "W6" at any text scale, plus the web's 8px padding.
    final labelWidth = MediaQuery.textScalerOf(context).scale(10) * 2 + 8;

    Widget row(Widget label, List<Widget> cells) => Row(
      spacing: _gap,
      children: [
        SizedBox(width: labelWidth, child: label),
        for (final cell in cells) Expanded(child: cell),
      ],
    );

    Widget cell(int day) {
      final amount = (expensePerDay[day] ?? 0).abs();
      return HeatCell(
        key: ValueKey(day),
        color: heatColor(amount, max, _stops),
        isCurrent: month == now.month && day == now.day,
        message: '$day ${monthLabel(month)} · ${formatAmount(amount, currency)}',
        height: _cellHeight,
      );
    }

    return AppCard(
      title: 'Expense density',
      icon: LucideIcons.layoutGrid,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: labelWidth + 7 * (_cellWidth + _gap)),
              child: Column(
                spacing: _gap,
                children: [
                  row(const SizedBox(), [
                    for (final day in _weekdays)
                      FittedBox(fit: BoxFit.scaleDown, child: Text(day, style: style)),
                  ]),
                  for (var i = 0; i < weeks.length; i++)
                    row(Text('W${i + 1}', style: style), [
                      for (final day in weeks[i]) day == null ? const SizedBox(height: _cellHeight) : cell(day),
                    ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const HeatLegend(_stops),
          ],
        ),
      ),
    );
  }
}
