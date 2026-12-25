import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../models/category.dart';
import '../models/overview.dart';
import '../models/pocket.dart';
import '../widgets/category_donut_card.dart';
import '../widgets/data_view.dart';
import '../widgets/empty_state.dart';
import 'dashboard/spending_chart_card.dart';
import 'dashboard/total_balance_card.dart';

typedef _Data = ({List<Pocket> pockets, Overview overview, Categories categories});

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.session});

  final Session session;

  // Not the record `.wait`: its ParallelWaitError would hide the ApiException from DataView.
  Future<_Data> _load(Fetch get) async {
    final results = await Future.wait<Object>([
      fetchPockets(get),
      fetchOverview(get),
      fetchCategories(get),
    ]);
    return (
      pockets: results[0] as List<Pocket>,
      overview: results[1] as Overview,
      categories: results[2] as Categories,
    );
  }

  @override
  Widget build(BuildContext context) => DataView<_Data>(
    session: session,
    load: _load,
    builder: (context, data) {
      if (data.pockets.isEmpty) {
        return const Center(
          child: EmptyStateCard(
            icon: LucideIcons.walletCards,
            title: 'No pockets yet',
            description: 'Create your first pocket in the web app to start tracking balances and transactions.',
          ),
        );
      }
      final overview = data.overview;
      final currency = overview.pockets.firstOrNull?.currency ?? 'USD';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          // One VoiceOver stop per card, instead of one for the whole page.
          for (final card in [
            TotalBalanceCard(overview: overview, currency: currency),
            CategoryDonutCard(
              categories: [
                for (final e in overview.expensesByCategory)
                  (category: data.categories[e.categoryId], total: e.total),
              ],
              currency: currency,
            ),
            SpendingChartCard(overview: overview, currency: currency),
          ])
            Semantics(container: true, child: card),
        ],
      );
    },
  );
}
