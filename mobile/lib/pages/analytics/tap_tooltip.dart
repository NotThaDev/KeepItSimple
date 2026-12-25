import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// The web's inverted tooltip, opened with a tap.
class TapTooltip extends StatelessWidget {
  const TapTooltip({super.key, required this.message, required this.duration, required this.child});

  final String message;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: duration,
      excludeFromSemantics: true,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: c.foreground, borderRadius: BorderRadius.circular(8)),
      textStyle: appText(12, color: c.background),
      child: child,
    );
  }
}
