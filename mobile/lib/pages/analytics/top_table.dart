import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/analytics.dart';
import '../../models/category.dart';
import '../../models/transaction.dart';
import '../../theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import 'category_badge.dart';

class TopColumn<T> {
  const TopColumn({required this.header, required this.width, required this.cell, this.flex = false});

  final String header;

  /// At text scale 1; grows with the text scale.
  final double width;

  /// Takes the width the other columns leave free.
  final bool flex;
  final Widget Function(T row, int index) cell;
}

TopColumn<T> rankColumn<T>() => TopColumn<T>(
  header: '#',
  width: 40,
  cell: (_, index) => Builder(
    builder: (context) => Text('${index + 1}', style: TextStyle(color: context.colors.mutedForeground)),
  ),
);

/// Shrinks a long amount: cutting its digits would show a wrong number.
Widget amountCell(double amount, String currency) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(
    formatAmount(amount, currency),
    style: const TextStyle(fontWeight: FontWeight.w500, fontVariations: [FontVariation('wght', 500)]),
  ),
);

class TopTableCard<T> extends StatelessWidget {
  const TopTableCard({
    super.key,
    required this.title,
    required this.rows,
    required this.columns,
    required this.emptyTitle,
    required this.emptyDescription,
  });

  final String title;
  final List<T> rows;
  final List<TopColumn<T>> columns;
  final String emptyTitle;
  final String emptyDescription;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14);

    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );

    return AppCard(
      title: title,
      icon: LucideIcons.listOrdered,
      child: rows.isEmpty
          ? EmptyWidgetState(title: emptyTitle, description: emptyDescription)
          : LayoutBuilder(
              builder: (context, constraints) {
                final total = columns.fold(0.0, (sum, column) => sum + column.width * scale);
                final spare = math.max(0.0, constraints.maxWidth - total);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DefaultTextStyle.merge(
                    style: appText(14, color: c.foreground),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(),
                      columnWidths: {
                        for (var i = 0; i < columns.length; i++)
                          i: FixedColumnWidth(columns[i].width * scale + (columns[i].flex ? spare : 0)),
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      border: TableBorder(horizontalInside: BorderSide(color: c.border)),
                      children: [
                        TableRow(
                          children: [
                            for (final column in columns)
                              padded(Text(column.header, style: appText(14, weight: FontWeight.w500, color: c.foreground))),
                          ],
                        ),
                        for (var i = 0; i < rows.length; i++)
                          TableRow(children: [for (final column in columns) padded(column.cell(rows[i], i))]),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// The table of the largest transactions of the income and expense views.
class TopTransactionsCard extends StatelessWidget {
  const TopTransactionsCard({
    super.key,
    required this.title,
    required this.transactions,
    required this.pockets,
    required this.categories,
    required this.currency,
    required this.emptyTitle,
    required this.emptyDescription,
  });

  final String title;
  final List<Transaction> transactions;
  final List<PocketTotal> pockets;
  final Categories categories;
  final String currency;
  final String emptyTitle;
  final String emptyDescription;

  @override
  Widget build(BuildContext context) {
    final names = {for (final entry in pockets) entry.pocket.id: entry.pocket.name};
    return TopTableCard<Transaction>(
      title: title,
      rows: transactions,
      emptyTitle: emptyTitle,
      emptyDescription: emptyDescription,
      columns: [
        rankColumn(),
        TopColumn(header: 'Amount', width: 112, cell: (t, _) => amountCell(t.amount, currency)),
        TopColumn(
          header: 'Date',
          width: 112,
          cell: (t, _) => Text('${t.date.day} ${monthLabel(t.date.month)} ${t.date.year}'),
        ),
        TopColumn(header: 'Category', width: 128, cell: (t, _) => CategoryBadge(categories[t.categoryId])),
        TopColumn(header: 'Pocket', width: 112, cell: (t, _) => Text(names[t.pocketId] ?? '-')),
      ],
    );
  }
}
