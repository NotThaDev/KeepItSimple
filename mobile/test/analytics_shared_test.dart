import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';
import 'package:keepitsimple/models/category.dart';
import 'package:keepitsimple/models/pocket.dart';
import 'package:keepitsimple/models/transaction.dart';
import 'package:keepitsimple/pages/analytics/category_badge.dart';
import 'package:keepitsimple/pages/analytics/chart.dart';
import 'package:keepitsimple/pages/analytics/heat.dart';
import 'package:keepitsimple/pages/analytics/pocket_list.dart';
import 'package:keepitsimple/pages/analytics/stat_card.dart';
import 'package:keepitsimple/pages/analytics/top_table.dart';
import 'package:keepitsimple/theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

final _categories = Categories(const [
  Category(id: 3, key: 'Food', name: 'Food', color: Color(0xFF22C55E), icon: 'Tag'),
  Category(id: 7, key: 'RentalIncome', name: 'Rental Income', color: Color(0xFF0EA5E9), icon: 'Tag'),
  Category(id: 1001, key: null, name: 'Etsy shop', color: Color(0xFFEC4899), icon: 'Tag'),
]);
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _series = <ChartSeries>[
  (label: 'Income', color: Colors.green, swatch: null),
  (label: 'Expenses', color: Colors.red, swatch: Colors.pink),
];
final _pockets = <PocketTotal>[
  for (var i = 1; i <= 5; i++)
    (
      pocket: Pocket(id: i, name: 'A pocket with a rather long name $i', balance: 0, currency: 'EUR'),
      total: i * 1234567.0,
    ),
];

Future<void> pump(WidgetTester tester, Widget child, {Brightness brightness = Brightness.light, double scale = 1.5}) async {
  tester.view.physicalSize = const Size(375, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [child])),
    ),
  );
  await tester.pumpAndSettle();
}

Widget bars({int? selected, bool stacked = false, List<List<double?>>? values}) => AnalyticsBarChart(
  labels: _months,
  series: _series,
  values:
      values ??
      [
        for (var i = 0; i < 12; i++) i == 11 ? [1000, 20] : [i * 1000000.0, i.isEven ? null : -50.0],
      ],
  currency: 'EUR',
  height: 200,
  maxBarWidth: 28,
  selectedIndex: selected,
  stacked: stacked,
);

void main() {
  final shared = <String, Widget>{
    'stat card': AnalyticsStatCard(
      title: 'Put aside',
      icon: LucideIcons.piggyBank,
      value: '€123,456,789,012.00',
      info: 'Some information',
      delta: monthDelta(10, 1234567890, 'EUR'),
    ),
    'pocket list': PocketListCard(title: 'By pocket', pockets: _pockets, emptyTitle: 'None', emptyDescription: 'None'),
    'empty pocket list': const PocketListCard(title: 'By pocket', pockets: [], emptyTitle: 'None', emptyDescription: 'No'),
    'badge': CategoryBadge(_categories[7]),
    'transactions': TopTransactionsCard(
      title: 'Top',
      transactions: [
        Transaction(id: 1, amount: 12345678, date: DateTime(2026, 12, 3), categoryId: 1001, pocketId: 9),
      ],
      pockets: _pockets,
      categories: _categories,
      currency: 'EUR',
      emptyTitle: 'None',
      emptyDescription: 'None',
    ),
    'savings table': TopTableCard<CategoryTotal>(
      title: 'Top savings',
      rows: const [(categoryId: 1001, total: 1234567)],
      columns: [
        rankColumn(),
        TopColumn(header: 'Category', width: 128, flex: true, cell: (e, _) => CategoryBadge(_categories[e.categoryId])),
        TopColumn(header: 'Amount', width: 112, cell: (e, _) => amountCell(e.total, 'EUR')),
      ],
      emptyTitle: 'None',
      emptyDescription: 'None',
    ),
    'empty table': const TopTableCard<int>(
      title: 'Top',
      rows: [],
      columns: [],
      emptyTitle: 'None',
      emptyDescription: 'None',
    ),
    'grouped bars': bars(selected: 3),
    'stacked bars': bars(stacked: true),
    'zero bars': bars(values: List.filled(12, [0, 0])),
    'line': const AnalyticsLineChart(
      days: [1, 2, 3],
      xTicks: [1, 3],
      series: [
        (label: 'Last month', color: Colors.grey, swatch: null, values: [1, 2, 3]),
        (label: 'This month', color: Colors.red, swatch: null, values: [2, null, null]),
      ],
      currency: 'EUR',
      height: 150,
      semanticsLabel: 'Spending pace',
    ),
    'heat': const Column(
      children: [
        HeatLegend([Colors.red, Colors.blue]),
        HeatCell(color: Colors.red, isCurrent: true, message: '1 Dec', height: 20),
      ],
    ),
  };

  for (final entry in shared.entries) {
    testWidgets('${entry.key} fits in light and dark at text scale 1.5', (tester) async {
      for (final brightness in Brightness.values) {
        await pump(tester, entry.value, brightness: brightness);
        expect(tester.takeException(), isNull, reason: brightness.name);
      }
    });
  }

  testWidgets('delta colours and arrows follow upIsGood', (tester) async {
    expect(monthDelta(5, 5, 'EUR'), isNull);
    expect(monthDelta(7, 5, 'EUR'), (text: '€2.00', isUp: true, isGood: true));
    expect(monthDelta(7, 5, 'EUR', upIsGood: false)!.isGood, isFalse);
    expect(monthDelta(3, 5, 'EUR', upIsGood: false)!.isGood, isTrue);
  });

  testWidgets('tapping a band shows the tooltip and tapping again hides it', (tester) async {
    await pump(tester, bars(), scale: 1);
    final band = find.bySemanticsLabel('Dec: Income €1,000.00, Expenses €20.00');
    await tester.tap(band);
    await tester.pump();
    expect(find.text('€1,000.00'), findsOneWidget);
    await tester.tap(band);
    await tester.pump();
    expect(find.text('€1,000.00'), findsNothing);
  });

  testWidgets('the tooltip goes away when its band loses its values', (tester) async {
    await pump(tester, bars(), scale: 1);
    await tester.tap(find.bySemanticsLabel('Dec: Income €1,000.00, Expenses €20.00'));
    await tester.pump();
    await pump(tester, bars(values: List.filled(12, [null, null])), scale: 1);
    expect(find.text('Income'), findsOneWidget); // only the legend
    expect(tester.takeException(), isNull);
  });

  testWidgets('line chart tooltip', (tester) async {
    await pump(tester, shared['line']!, scale: 1);
    await tester.tap(find.bySemanticsLabel('Spending pace'));
    await tester.pump();
    expect(find.text('€2.00'), findsOneWidget); // middle day: only last month
    await tester.tap(find.bySemanticsLabel('Spending pace'));
    await tester.pump();
    expect(find.text('€2.00'), findsNothing);
  });

  testWidgets('the selected month is always labelled', (tester) async {
    for (var selected = 0; selected < 12; selected++) {
      await pump(tester, bars(selected: selected));
      expect(find.text(_months[selected]), findsOneWidget);
    }
    expect(_months.where((m) => find.text(m).evaluate().isNotEmpty).length, lessThan(12));
  });

  testWidgets('pocket list pages through sorted pockets', (tester) async {
    await pump(tester, shared['pocket list']!, scale: 1);
    expect(find.text('A pocket with a rather long name 5'), findsOneWidget);
    expect(find.text('A pocket with a rather long name 2'), findsNothing);
  });

  testWidgets('a long pocket name keeps its text size in the table', (tester) async {
    await pump(
      tester,
      TopTransactionsCard(
        title: 'Top',
        transactions: [Transaction(id: 1, amount: 5, date: DateTime(2026, 12, 3), categoryId: 3, pocketId: 1)],
        pockets: _pockets,
        categories: _categories,
        currency: 'EUR',
        emptyTitle: 'None',
        emptyDescription: 'None',
      ),
      scale: 1,
    );
    final name = find.text('A pocket with a rather long name 1');
    expect(tester.getRect(name).height, tester.getSize(name).height);
    expect(tester.getSize(name).width, lessThanOrEqualTo(96));
  });
}
