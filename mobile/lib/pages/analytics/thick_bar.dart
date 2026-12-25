import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// A bar thicker than the 4px of AppProgress. [fraction] is 0 to 1.
class ThickBar extends StatelessWidget {
  const ThickBar({super.key, required this.fraction, required this.height, required this.color});

  final double fraction;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final value = fraction.clamp(0, 1).toDouble();
    return Semantics(
      value: '${(value * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: height,
          color: context.colors.muted,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
            ),
          ),
        ),
      ),
    );
  }
}
