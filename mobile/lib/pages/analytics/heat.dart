import 'package:material_ui/material_ui.dart';

import '../../theme.dart';
import 'tap_tooltip.dart';

class HeatLegend extends StatelessWidget {
  const HeatLegend(this.stops, {super.key});

  final List<Color> stops;

  @override
  Widget build(BuildContext context) {
    final style = appText(11, color: context.colors.mutedForeground);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text('Less', style: style),
        for (final color in stops)
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
          ),
        Text('More', style: style),
      ],
    );
  }
}

/// Fills the width it is given, so put it in an [Expanded] or a sized box.
class HeatCell extends StatelessWidget {
  const HeatCell({super.key, required this.color, required this.isCurrent, required this.message, required this.height});

  final Color color;
  final bool isCurrent;
  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TapTooltip(
      message: message,
      duration: const Duration(seconds: 4),
      child: Semantics(
        container: true,
        button: true,
        label: message,
        child: Container(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            // Ring outside the cell that does not change the layout.
            boxShadow: isCurrent
                ? [BoxShadow(color: c.foreground, spreadRadius: 3), BoxShadow(color: c.background, spreadRadius: 1)]
                : null,
          ),
        ),
      ),
    );
  }
}
