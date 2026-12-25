import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../widgets/empty_state.dart';

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    padding: EdgeInsets.all(16),
    child: Center(
      child: EmptyStateCard(
        title: 'Coming soon',
        description: 'This page arrives with the next update.',
        icon: LucideIcons.chartNoAxesCombined,
      ),
    ),
  );
}
