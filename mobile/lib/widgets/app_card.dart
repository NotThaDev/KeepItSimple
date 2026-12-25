import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    this.title,
    this.value,
    this.icon,
    required this.child,
  });

  final String? title;
  final String? value;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasHeader = title != null || value != null || icon != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.foreground.withValues(alpha: 0.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(14, color: c.mutedForeground),
                        ),
                      if (title != null && value != null)
                        const SizedBox(height: 4),
                      if (value != null)
                        Text(
                          value!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(
                            24,
                            weight: FontWeight.w500,
                            color: c.foreground,
                          ),
                        ),
                    ],
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 20, color: c.primary),
                  ),
                ],
              ],
            ),
          if (hasHeader) const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
