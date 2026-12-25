import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';
import 'package:keepitsimple/models/category.dart';
import 'package:keepitsimple/pages/analytics/expense_view.dart';
import 'package:keepitsimple/pages/analytics/heat.dart';
import 'package:keepitsimple/pages/analytics/thick_bar.dart';
import 'package:keepitsimple/theme.dart';
import 'package:material_ui/material_ui.dart';

const _pocket = {'id': 1, 'name': 'A pocket with a rather long name', 'balance': 0, 'currency': 'EUR'};
const _ids = [2, 3, 1001, 999, 4];
final _categories = Categories(const [
  Category(id: 2, key: 'Rent', name: 'Rent', color: Color(0xFF22C55E), icon: 'Tag'),
  Category(id: 3, key: 'Food', name: 'Food', color: Color(0xFF0EA5E9), icon: 'Tag'),
  Category(id: 4, key: 'Travel', name: 'Travel', color: Color(0xFF8B5CF6), icon: 'Tag'),
  Category(id: 1001, key: null, name: 'Etsy shop', color: Color(0xFFEC4899), icon: 'Tag'),
]);

ExpenseAnalytics _data({double expenses = -1234567.89, double fixed = -1234000.5, double rate = 0.42}) =>
    ExpenseAnalytics.fromJson({
      'totalMonthlyExpenses': expenses.abs(),
      'previousMonthExpenses': 100,
      'dailyBurn': 41152.26,
      'monthProjection': 1275720.15,
      'monthlyIncome': 2000000,
      'spendingRate': rate,
      'projectedSpendingRate': 12.5,
      'previousMonthSpendingRate': 0.5,
      'fixedExpenses': fixed,
      'topExpenses': [
        {'id': 1, 'amount': -1234567.89, 'date': '2026-12-03T10:00:00', 'categoryId': 2, 'pocketId': 1},
      ],
      'expensePerDay': {'3': -12, '10': -1234567.89},
      'expenseByCategory': [
        for (var i = 0; i < _ids.length; i++) {'categoryId': _ids[i], 'total': -1234567.89 / (i + 1)},
      ],
      'monthlySpendingPace': [
        for (var day = 1; day <= 31; day++)
          {'day': day, 'thisMonth': day > 25 ? null : day * 1000.0, 'lastMonth': day * 500.0},
      ],
      'monthlySpendComparison': [
        for (var month = 1; month <= 12; month++)
          {'month': month, 'thisYear': month == 12 ? null : month * 100000.0, 'lastYear': 50000},
      ],
      'expensePerPocket': [
        {'pocket': _pocket, 'total': -1234567.89},
      ],
    });

Future<void> _pump(
  WidgetTester tester,
  ExpenseAnalytics data, {
  Brightness brightness = Brightness.light,
  double scale = 1,
  int month = 12,
  Size size = const Size(375, 667),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExpenseView(analytics: data, categories: _categories, month: month, now: DateTime(2026, 12, 25)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _titles = [
  'Spending pace',
  'Income coverage',
  'Expenses by category',
  'Fixed vs variable',
  'Monthly spend',
  'Expense density',
  'Expenses by pocket',
  'Top expenses this month',
];

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('fits 375px, ${brightness.name}, text scale $scale', (tester) async {
        await _pump(tester, _data(), brightness: brightness, scale: scale);
        expect(tester.takeException(), isNull);
        final tops = [for (final title in _titles) tester.getTopLeft(find.text(title)).dy];
        expect(tops, [...tops]..sort());
      });
    }
  }

  testWidgets('fixed legend sits beside the donut when there is room', (tester) async {
    await _pump(tester, _data(), size: const Size(700, 800));
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.text('Variable')).dx, greaterThan(tester.getCenter(find.text('Fixed').first).dx + 100));
  });

  testWidgets('a single fixed entry renders', (tester) async {
    await _pump(tester, _data(fixed: -9999999));
    expect(tester.takeException(), isNull);
    expect(find.text('Variable'), findsNothing);
    expect(find.text('100%'), findsWidgets);
  });

  testWidgets('empty data shows every empty state', (tester) async {
    await _pump(tester, ExpenseAnalytics.fromJson({}), scale: 1.5);
    expect(tester.takeException(), isNull);
    for (final text in [
      'No spending yet',
      'Daily spending this month will be charted here.',
      'Expenses recorded this month will appear here by category.',
      'Fixed and variable expenses this month will appear here.',
      'No spending this year',
      'Monthly spending will be compared here once you record expenses.',
      'No pockets to show',
      'Expenses per pocket this month will appear here.',
      'Your largest expenses this month will be listed here.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('No expenses yet'), findsNWidgets(3));
  });

  testWidgets('spending over income caps at 100%', (tester) async {
    await _pump(tester, _data(rate: 1.7));
    expect(find.text('100% Spent'), findsOneWidget);
  });

  testWidgets('category list pages by four', (tester) async {
    await _pump(tester, _data());
    expect(find.text('Travel'), findsNothing);
    final next = find.bySemanticsLabel('Next Page').first;
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Travel'), findsOneWidget);
    expect(find.text('Food'), findsNothing);
  });

  testWidgets('custom and unknown categories in the list', (tester) async {
    await _pump(tester, _data());
    expect(find.text('Etsy shop'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(tester.widgetList<ThickBar>(find.byType(ThickBar)).any((bar) => bar.color == const Color(0xFFEC4899)), isTrue);
  });

  testWidgets('tapping a day shows its tooltip', (tester) async {
    await _pump(tester, _data());
    final day = find.byKey(const ValueKey(3));
    await tester.ensureVisible(day);
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(find.text('3 Dec · €12.00'), findsOneWidget);
    expect(tester.widgetList<HeatCell>(find.byType(HeatCell)).where((cell) => cell.isCurrent).length, 1);
  });

  for (final (month, days) in [(2, 28), (1, 31)]) {
    testWidgets('month $month has $days day cells', (tester) async {
      await _pump(tester, _data(), month: month);
      final cells = tester.widgetList<HeatCell>(find.byType(HeatCell));
      expect(cells.length, days);
      expect(cells.any((cell) => cell.isCurrent), isFalse);
    });
  }
}
