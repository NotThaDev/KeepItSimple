import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';
import 'package:keepitsimple/models/category.dart';
import 'package:keepitsimple/pages/analytics/income_view.dart';
import 'package:keepitsimple/theme.dart';
import 'package:material_ui/material_ui.dart';

final _categories = Categories(const [
  Category(id: 1, key: 'Salary', name: 'Salary', color: Color(0xFF22C55E), icon: 'Tag'),
  Category(id: 5, key: 'Interest', name: 'Interest', color: Color(0xFF0EA5E9), icon: 'Tag'),
  Category(id: 6, key: 'Dividends', name: 'Dividends', color: Color(0xFF8B5CF6), icon: 'Tag'),
  Category(id: 7, key: 'RentalIncome', name: 'Rental Income', color: Color(0xFFF59E0B), icon: 'Tag'),
  Category(id: 8, key: 'Refund', name: 'Refund', color: Color(0xFF64748B), icon: 'Tag'),
  Category(id: 1001, key: null, name: 'Etsy shop', color: Color(0xFFEC4899), icon: 'Tag'),
]);

const _big = 1234567.89;
const _pocket = {'id': 1, 'name': 'A pocket with a rather long name', 'balance': 10, 'currency': 'EUR'};

IncomeAnalytics _data({double net = 900000}) => IncomeAnalytics.fromJson({
  'totalMonthlyIncome': _big,
  'netMonthlyIncome': net,
  'monthlyExpenses': 334567.89,
  'previousMonthIncome': 1000000,
  'sixMonthAverageIncome': _big,
  'savingsRate': 0.25,
  'monthlyActiveIncome': 1200000,
  'monthlyPassiveIncome': 34567.89,
  'monthlyIncomeByCategory': [
    {'categoryId': 1, 'total': 1200000},
    {'categoryId': 7, 'total': 34567.89},
  ],
  'twelveMonthIncomeTrend': [
    for (var month = 1; month <= 12; month++)
      {
        'month': month,
        'categoryIds': {'1': month == 12 ? 7654321.5 : _big, '7': 34567.89, '8': 0, '1001': 10},
      },
  ],
  'monthlyIncomePerPocket': [
    {'pocket': _pocket, 'total': _big},
  ],
  'topMonthlyIncome': [
    {'id': 1, 'amount': _big, 'date': '2026-12-03T10:00:00', 'categoryId': 1001, 'pocketId': 1},
    {'id': 2, 'amount': 1, 'date': '2026-12-04T10:00:00', 'categoryId': 999, 'pocketId': 1},
  ],
});

Future<void> _pump(
  WidgetTester tester,
  IncomeAnalytics data, {
  Brightness brightness = Brightness.light,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(375, 667);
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
          child: IncomeView(analytics: data, categories: _categories, month: 3),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('fits 375px, ${brightness.name}, scale $scale', (tester) async {
        await _pump(tester, _data(), brightness: brightness, scale: scale);
        expect(tester.takeException(), isNull);
        final tops = [
          for (final title in [
            'Savings rate',
            'Income by category',
            'Monthly cash flow',
            '12-month income trend',
            'Income by pocket',
            'Active vs Passive',
            'Top income this month',
          ])
            tester.getTopLeft(find.text(title)).dy,
        ];
        expect(tops, [...tops]..sort());
        expect(find.text('Interest, Dividends, Rental Income'), findsOneWidget);
      });
    }
  }

  testWidgets('custom and unknown categories in the legend and table', (tester) async {
    await _pump(tester, _data());
    // Once in the trend legend, once in the table badge.
    final custom = tester.widgetList<Text>(find.text('Etsy shop')).toList();
    expect(custom.length, 2);
    expect(custom.where((text) => text.style?.color == const Color(0xFFEC4899)).length, 1);
    final dots = tester.widgetList<Container>(find.byType(Container)).map((box) => box.decoration).whereType<BoxDecoration>();
    expect(dots.any((dot) => dot.color == const Color(0xFFEC4899)), isTrue);
    expect(find.text('Refund'), findsNothing); // only zero amounts
    expect(find.text('Other'), findsOneWidget);
  });

  testWidgets('empty data shows every empty state', (tester) async {
    await _pump(tester, IncomeAnalytics.fromJson({}), scale: 1.5);
    expect(tester.takeException(), isNull);
    // Donut and table share this title.
    expect(find.text('No income yet'), findsNWidgets(2));
    for (final text in [
      'Income recorded this month will appear here by category.',
      'No cash flow yet',
      'Income and expenses this month will appear here.',
      'No income this year',
      'Monthly income will be charted here once you record income.',
      'No pockets to show',
      'Income per pocket this month will appear here.',
      'Your largest income this month will be listed here.',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('tapping December shows its tooltip', (tester) async {
    await _pump(tester, _data());
    final december = find.bySemanticsLabel(RegExp('^Dec:'));
    await tester.ensureVisible(december);
    await tester.pumpAndSettle();
    expect(find.text('€7,654,321.50'), findsNothing);
    await tester.tap(december);
    await tester.pumpAndSettle();
    expect(find.text('€7,654,321.50'), findsOneWidget);
  });

  testWidgets('negative net does not crash', (tester) async {
    await _pump(tester, _data(net: -_big), scale: 1.5);
    expect(tester.takeException(), isNull);
  });
}
