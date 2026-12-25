import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../theme.dart';

class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.category, {super.key});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final color = category.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        category.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: appText(12, weight: FontWeight.w500, color: color),
      ),
    );
  }
}
