import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../theme.dart';
import '../../widgets/app_card.dart';
import 'tap_tooltip.dart';

typedef StatDelta = ({String text, bool isUp, bool isGood});

/// Null when nothing changed since last month.
StatDelta? monthDelta(double current, double previous, String currency, {bool upIsGood = true}) {
  if (current == previous) return null;
  final isUp = current > previous;
  return (text: formatAmount((current - previous).abs(), currency), isUp: isUp, isGood: isUp == upIsGood);
}

class AnalyticsStatCard extends StatelessWidget {
  const AnalyticsStatCard({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    this.description,
    this.info,
    this.delta,
  });

  final String title;
  final IconData icon;
  final String value;

  /// Shown only when there is no [delta].
  final String? description;
  final String? info;
  final StatDelta? delta;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final delta = this.delta;
    final deltaColor = delta != null && delta.isGood ? c.good : c.bad;
    return AppCard(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: appText(30, weight: FontWeight.w600, color: c.foreground)),
                ),
              ),
              if (info != null)
                TapTooltip(
                  message: info!,
                  duration: const Duration(seconds: 10),
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'More information',
                    hint: info,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(LucideIcons.info, size: 16, color: c.mutedForeground),
                    ),
                  ),
                ),
            ],
          ),
          if (delta != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(delta.isUp ? LucideIcons.arrowUpRight : LucideIcons.arrowDownRight, size: 16, color: deltaColor),
                const SizedBox(width: 4),
                Flexible(child: Text('${delta.text} vs last month', style: appText(14, color: deltaColor))),
              ],
            ),
          ] else if (description != null) ...[
            const SizedBox(height: 4),
            Text(description!, style: appText(14, color: c.mutedForeground)),
          ],
        ],
      ),
    );
  }
}
