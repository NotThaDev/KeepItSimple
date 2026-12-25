import 'package:material_ui/material_ui.dart';

/// The cards of a view. Each is its own VoiceOver element: without this, the whole page is read as one.
class CardColumn extends StatelessWidget {
  const CardColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [for (final child in children) Semantics(container: true, child: child)],
  );
}
