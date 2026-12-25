import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class AmountChip extends StatelessWidget {
  const AmountChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: appText(14, color: c.secondaryForeground),
      ),
    );
  }
}
