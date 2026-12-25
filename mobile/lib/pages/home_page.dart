import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../widgets/app_header.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/user_menu.dart';
import 'analytics_page.dart';
import 'dashboard_page.dart';
import 'pockets_page.dart';

// Same order as the bottom bar.
const _titles = ['Dashboard', 'Analytics', 'Pockets'];

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.session});

  final Session session;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            AppHeader(
              title: _titles[_index],
              trailing: UserMenu(session: widget.session),
            ),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: [
                  DashboardPage(session: widget.session),
                  AnalyticsPage(session: widget.session),
                  PocketsPage(session: widget.session),
                ],
              ),
            ),
            AppBottomNav(
              index: _index,
              onSelect: (i) => setState(() => _index = i),
            ),
          ],
        ),
      ),
    );
  }
}
