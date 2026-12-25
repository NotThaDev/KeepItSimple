import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Thin 4px bar, value 0-100.
class AppProgress extends StatelessWidget {
  const AppProgress({super.key, required this.value, this.color});

  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final percent = value.clamp(0, 100).toDouble();
    return Semantics(
      value: '${percent.round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 4,
          color: c.muted,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: percent / 100,
            heightFactor: 1,
            child: ColoredBox(color: color ?? c.primary),
          ),
        ),
      ),
    );
  }
}
