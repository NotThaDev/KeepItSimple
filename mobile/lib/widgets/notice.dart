import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Inline message box, as LockoutNotice.tsx. Neutral by default; [destructive] for errors.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.icon, required this.text, this.destructive = false});

  final IconData icon;
  final String text;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foreground = destructive ? c.destructive : c.foreground;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: destructive ? c.destructive.withValues(alpha: 0.1) : c.muted,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: destructive ? c.destructive.withValues(alpha: 0.3) : c.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: appText(14, color: foreground, height: 1.4))),
          ],
        ),
      ),
    );
  }
}
