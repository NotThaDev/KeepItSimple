import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';

class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.items,
    required this.pageSize,
    required this.itemBuilder,
  }) : assert(pageSize > 0);

  final List<T> items;
  final int pageSize;
  final Widget Function(BuildContext context, T item) itemBuilder;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final pageCount = (items.length / widget.pageSize).ceil();
    // Items can shrink (filters, deletes): never point past the last page.
    final lastPage = pageCount > 0 ? pageCount - 1 : 0;
    final page = math.min(_page, lastPage);
    final start = page * widget.pageSize;
    final end = math.min(start + widget.pageSize, items.length);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items.sublist(start, end))
          widget.itemBuilder(context, item),
        if (items.length > widget.pageSize)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppIconButton(
                  icon: LucideIcons.chevronLeft,
                  label: 'Previous Page',
                  onPressed: page > 0
                      ? () => setState(() => _page = page - 1)
                      : null,
                ),
                const SizedBox(width: 8),
                AppIconButton(
                  icon: LucideIcons.chevronRight,
                  label: 'Next Page',
                  onPressed: page < pageCount - 1
                      ? () => setState(() => _page = page + 1)
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
