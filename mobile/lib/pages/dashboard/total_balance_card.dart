import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/overview.dart';
import '../../models/pocket.dart';
import '../../theme.dart';
import '../../widgets/amount_chip.dart';
import '../../widgets/app_card.dart';
import '../../widgets/pager.dart';

/// Null when the balance did not change.
({bool up, double amount})? balanceDifference(double current, double previous) =>
    current == previous ? null : (up: current > previous, amount: (current - previous).abs());

String pocketPercent(double balance, double total) => (total == 0 ? 0 : balance / total * 100).toStringAsFixed(0);

class TotalBalanceCard extends StatelessWidget {
  const TotalBalanceCard({super.key, required this.overview, required this.currency});

  final Overview overview;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final symbol = currencySymbol(currency);
    final total = overview.currentMonthTotalBalance;
    final difference = balanceDifference(total, overview.previousMonthTotalBalance);
    final pockets = [...overview.pockets]..sort((a, b) => b.balance.compareTo(a.balance));

    return AppCard(
      title: 'Total balance',
      icon: LucideIcons.wallet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '$symbol ${total.toStringAsFixed(2)}',
              style: appText(30, weight: FontWeight.w600, color: c.foreground),
            ),
          ),
          const SizedBox(height: 4),
          if (difference != null)
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '$symbol${difference.amount.toStringAsFixed(2)}',
                  style: appText(16, color: difference.up ? c.good : c.bad),
                ),
                Icon(
                  difference.up ? LucideIcons.arrowUpRight : LucideIcons.arrowDownRight,
                  size: 16,
                  color: difference.up ? c.good : c.bad,
                ),
                Text('from last month', style: appText(12, color: c.mutedForeground)),
              ],
            ),
          const SizedBox(height: 20),
          Text('Balances by pocket', style: appText(14, color: c.mutedForeground)),
          const SizedBox(height: 8),
          PagedList<Pocket>(
            items: pockets,
            pageSize: 3,
            itemBuilder: (context, pocket) => _PocketRow(pocket: pocket, total: total),
          ),
        ],
      ),
    );
  }
}

class _PocketRow extends StatelessWidget {
  const _PocketRow({required this.pocket, required this.total});

  final Pocket pocket;
  final double total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
              child: Icon(LucideIcons.badge, size: 16, color: c.foreground),
            ),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(pocket.name, style: appText(16, weight: FontWeight.w600, color: c.foreground)),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.25),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '- ${pocketPercent(pocket.balance, total)}%',
                        style: appText(12, color: c.mutedForeground),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AmountChip('${currencySymbol(pocket.currency)}${pocket.balance.toStringAsFixed(2)}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
