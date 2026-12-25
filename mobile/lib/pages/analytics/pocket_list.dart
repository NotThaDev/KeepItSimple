import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/analytics.dart';
import '../../theme.dart';
import '../../widgets/amount_chip.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pager.dart';
import '../../widgets/progress_bar.dart';
import 'calculations.dart';

class PocketListCard extends StatelessWidget {
  const PocketListCard({
    super.key,
    required this.title,
    required this.pockets,
    required this.emptyTitle,
    required this.emptyDescription,
  });

  final String title;
  final List<PocketTotal> pockets;
  final String emptyTitle;
  final String emptyDescription;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sorted = [...pockets]..sort((a, b) => b.total.abs().compareTo(a.total.abs()));
    final max = maxAbs(sorted.map((entry) => entry.total));
    return AppCard(
      title: title,
      icon: LucideIcons.wallet,
      child: sorted.isEmpty
          ? EmptyWidgetState(title: emptyTitle, description: emptyDescription)
          : PagedList<PocketTotal>(
              items: sorted,
              pageSize: 3,
              itemBuilder: (context, entry) => Padding(
                // A gap above every row but the first of its page.
                padding: EdgeInsets.only(top: sorted.indexOf(entry) % 3 == 0 ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.pocket.name,
                            style: appText(14, weight: FontWeight.w600, color: c.foreground),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: AmountChip(formatAmount(entry.total, entry.pocket.currency))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AppProgress(value: percentOf(entry.total.abs(), max)),
                  ],
                ),
              ),
            ),
    );
  }
}
