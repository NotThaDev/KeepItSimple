import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/analytics.dart';
import 'package:keepitsimple/models/category.dart';
import 'package:keepitsimple/pages/analytics/saving_view.dart';
import 'package:keepitsimple/theme.dart';
import 'package:material_ui/material_ui.dart';

final _categories = Categories(const [
  Category(id: 10, key: 'Savings', name: 'Savings', color: Color(0xFF22C55E), icon: 'Tag'),
  Category(id: 11, key: 'Investments', name: 'Investments', color: Color(0xFF0EA5E9), icon: 'Tag'),
]);

Map<String, dynamic> _data({double leftOver = 1234567.89, double? saved = 1234.5, double income = 2000000}) => {
  'totalMonthlySavings': saved,
  'previousMonthSavings': 100,
  'savingsRate': 0.1,
  'captureRate': 0.5,
  'leftOver': leftOver,
  'monthlyExpenses': 765432.11,
  'monthlyIncome': income,
  'currency': 'EUR',
  'monthlySavings': [
    for (var month = 1; month <= 12; month++)
      {'month': month, 'leftover': month * 100, 'saved': month * 10, 'savingRate': month == 12 ? 0.1 : month / 100},
  ],
  'savingsByCategory': [
    {'categoryId': 10, 'total': 1234567.89},
    {'categoryId': 11, 'total': 50},
  ],
  'topSavings': [
    {'categoryId': 11, 'total': 1234567.89},
  ],
};

Future<void> _pump(
  WidgetTester tester,
  Map<String, dynamic> json, {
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
          child: SavingView(analytics: SavingAnalytics.fromJson(json), categories: _categories, month: 12),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAndExpect(WidgetTester tester, String label, String shown) async {
  final target = find.bySemanticsLabel(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(find.text(shown), findsOneWidget);
}

void main() {
  testWidgets('fits in light and dark at text scale 1 and 1.5', (tester) async {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.5]) {
        await _pump(tester, _data(), brightness: brightness, scale: scale);
        expect(tester.takeException(), isNull, reason: '${brightness.name} $scale');
      }
    }
  });

  testWidgets('cards are in the web order', (tester) async {
    await _pump(tester, _data());
    final tops = [
      for (final title in [
        'Put aside',
        'Saving Rate',
        'Leftover Break Down',
        'Leftover vs Saved',
        'Leftover vs Saved - 12 months',
        'Savings rate - 12 months',
        'Savings by category',
        'Top savings this month',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('empty data shows every empty state', (tester) async {
    await _pump(tester, {}, scale: 1.5);
    expect(tester.takeException(), isNull);
    for (final text in [
      'No leftover yet',
      'Leftover and savings this month will appear here.',
      'No leftover this year',
      'Leftover and savings will be charted here by month.',
      'Savings recorded this month will appear here by category.',
      'Your largest savings this month will be listed here.',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('No savings yet'), findsNWidgets(2));
  });

  testWidgets('negative and null values, zero income', (tester) async {
    final json = _data(leftOver: -165.76, saved: 0, income: 0);
    json['monthlySavings'] = [
      for (var month = 1; month <= 12; month++)
        {'month': month, 'leftover': month == 12 ? -165.76 : null, 'saved': null, 'savingRate': null},
    ];
    await _pump(tester, json, scale: 1.5);
    expect(tester.takeException(), isNull);
    final bars = tester.widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox));
    expect(bars.map((bar) => bar.widthFactor), List.filled(5, 0));
  });

  testWidgets('tapping a month shows its tooltip', (tester) async {
    await _pump(tester, _data());
    await _tapAndExpect(tester, 'Dec: Leftover €1,200.00, Saved €120.00', '€1,200.00');
    await _tapAndExpect(tester, 'Dec · 10%', 'Dec · 10%');
  });

  testWidgets('VoiceOver reads the cards and the info button apart', (tester) async {
    await _pump(tester, _data());
    expect(find.bySemanticsLabel('More information'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Leftover\n(?!.*Put aside)', dotAll: true)), findsOneWidget);
  });
}
