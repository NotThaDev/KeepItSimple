import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../models/analytics.dart';
import '../models/category.dart';
import '../theme.dart';
import '../widgets/data_view.dart';
import 'analytics/expense_view.dart';
import 'analytics/income_view.dart';
import 'analytics/saving_view.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

enum AnalyticsView {
  income('Income Analytics'),
  expense('Expense Analytics'),
  saving('Saving Analytics');

  const AnalyticsView(this.label);

  final String label;
}

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key, required this.session, this.now = DateTime.now});

  final Session session;
  final DateTime Function() now;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  AnalyticsView _view = AnalyticsView.income;
  late int _month = widget.now().month;
  // The date can change while the app is in the background.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  // Not the record `.wait`: its ParallelWaitError would hide the ApiException from DataView.
  Future<(T, Categories)> _withCategories<T extends Object>(Fetch get, Future<T> analytics) async {
    final results = await Future.wait<Object>([analytics, fetchCategories(get)]);
    return (results[0] as T, results[1] as Categories);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    // After New Year the selected month may not exist yet.
    final month = math.min(_month, now.month);
    final key = ValueKey((_view, month));
    final session = widget.session;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            spacing: 8,
            children: [
              SizedBox(
                width: 160,
                child: _Selector<int>(
                  tooltip: 'Select month',
                  value: month,
                  items: () => [for (var i = 1; i <= widget.now().month; i++) i],
                  label: (month) => _monthNames[month - 1],
                  onSelected: (value) => setState(() => _month = value),
                ),
              ),
              Expanded(
                child: _Selector<AnalyticsView>(
                  tooltip: 'Select view',
                  value: _view,
                  items: () => AnalyticsView.values,
                  label: (view) => view.label,
                  onSelected: (value) => setState(() => _view = value),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_view) {
            AnalyticsView.income => DataView<(IncomeAnalytics, Categories)>(
              key: key,
              session: session,
              load: (get) => _withCategories(get, fetchIncomeAnalytics(get, month)),
              builder: (context, data) => IncomeView(analytics: data.$1, categories: data.$2, month: month),
            ),
            AnalyticsView.expense => DataView<(ExpenseAnalytics, Categories)>(
              key: key,
              session: session,
              load: (get) => _withCategories(get, fetchExpenseAnalytics(get, month)),
              builder: (context, data) => ExpenseView(analytics: data.$1, categories: data.$2, month: month, now: now),
            ),
            AnalyticsView.saving => DataView<(SavingAnalytics, Categories)>(
              key: key,
              session: session,
              load: (get) => _withCategories(get, fetchSavingAnalytics(get, month)),
              builder: (context, data) => SavingView(analytics: data.$1, categories: data.$2, month: month),
            ),
          },
        ),
      ],
    );
  }
}

/// The web's outlined select box, opening a menu.
class _Selector<T> extends StatelessWidget {
  const _Selector({
    required this.tooltip,
    required this.value,
    required this.items,
    required this.label,
    required this.onSelected,
  });

  final String tooltip;
  final T value;
  final List<T> Function() items;
  final String Function(T item) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = appText(14, color: c.foreground);
    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: value,
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.border),
      ),
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final item in items())
          PopupMenuItem<T>(
            value: item,
            child: Row(
              children: [
                Expanded(child: Text(label(item), style: style)),
                const SizedBox(width: 8),
                if (item == value)
                  Icon(LucideIcons.check, size: 16, color: c.foreground)
                else
                  const SizedBox(width: 16),
              ],
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.input),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(label(value), maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                ),
                const SizedBox(width: 8),
                Icon(LucideIcons.chevronDown, size: 16, color: c.mutedForeground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
