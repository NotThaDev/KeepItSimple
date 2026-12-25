import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../format.dart';
import '../models/overview.dart';
import '../models/pocket.dart';
import '../theme.dart';
import '../widgets/app_card.dart';
import '../widgets/data_view.dart';
import '../widgets/empty_state.dart';

class PocketsPage extends StatelessWidget {
  const PocketsPage({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => DataView<List<Pocket>>(
    session: session,
    load: fetchPockets,
    builder: (context, pockets) => pockets.isEmpty
        ? const Center(
            child: EmptyStateCard(
              icon: LucideIcons.walletCards,
              title: 'No pockets yet',
              description: 'Create a pocket in the web app to see it here.',
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              // One VoiceOver stop per card, instead of one for the whole page.
              for (final pocket in pockets) Semantics(container: true, child: _PocketCard(pocket)),
            ],
          ),
  );
}

class _PocketCard extends StatelessWidget {
  const _PocketCard(this.pocket);

  final Pocket pocket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  pocket.name.isEmpty ? 'Pocket' : pocket.name,
                  style: appText(18, weight: FontWeight.w600, color: c.foreground),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(LucideIcons.wallet, size: 20, color: c.primary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Balance', style: appText(14, color: c.mutedForeground)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${pocket.balance.toStringAsFixed(2)} ${currencySymbol(pocket.currency)}',
              style: appText(30, weight: FontWeight.w700, color: c.foreground),
            ),
          ),
        ],
      ),
    );
  }
}
