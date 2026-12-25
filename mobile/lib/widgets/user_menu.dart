import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../theme.dart';

/// Avatar that opens the account menu (user info and log out).
class UserMenu extends StatelessWidget {
  const UserMenu({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = session.user?.userName ?? '';
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    return PopupMenuButton<String>(
      tooltip: 'Open user menu',
      color: c.card,
      constraints: const BoxConstraints(minWidth: 224),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.border),
      ),
      offset: const Offset(0, 44),
      onSelected: (value) {
        if (value == 'logout') session.logout();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: appText(
                  14,
                  weight: FontWeight.w500,
                  color: c.foreground,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                session.user?.email ?? '',
                style: appText(12, color: c.mutedForeground),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(LucideIcons.logOut, size: 16, color: c.foreground),
              const SizedBox(width: 8),
              Text('Log out', style: appText(14, color: c.foreground)),
            ],
          ),
        ),
      ],
      // The tooltip is the label; without this the initial is read too.
      child: ExcludeSemantics(
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.muted,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                initial,
                style: appText(
                  14,
                  weight: FontWeight.w500,
                  color: c.foreground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
