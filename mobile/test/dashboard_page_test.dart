import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/pages/dashboard_page.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/category_donut_card.dart';
import 'package:material_ui/material_ui.dart';

const longName = 'Holiday fund for a very long trip across many faraway countries';

Map<String, dynamic> pocket(int id, String name, num balance) =>
    {'id': id, 'name': name, 'balance': balance, 'currency': 'EUR', 'transactions': []};

final pockets = [
  pocket(1, 'Daily', 120.5),
  pocket(2, longName, 123456789012.34),
  pocket(3, 'Cash', 40),
  pocket(4, 'Fourth', 30),
  pocket(5, 'Old card', -12.3),
];

Map<String, dynamic> overview({bool spending = true}) => {
  'currentMonthTotalBalance': 123456789190.54,
  'previousMonthTotalBalance': 10,
  'monthlyTotalExpenses': spending ? -321.5 : 0,
  'previousMonthTotalExpenses': spending ? -200 : 0,
  'monthlyExpensesDailyComparison': [
    for (var day = 1; day <= 31; day++)
      {
        'day': day,
        'thisMonth': spending && day % 4 == 2 ? -day * 3.5 : 0,
        'lastMonth': spending && day % 5 == 0 ? -day * 2 : 0,
      },
  ],
  'monthlyExpensesByCategory': [
    if (spending) ...[
      {'categoryId': 2, 'total': -200},
      {'categoryId': 1001, 'total': -100},
      {'categoryId': 9999, 'total': -21.5},
    ],
  ],
  'expensesPerPocket': [
    for (final p in pockets) {'pocket': p, 'total': 0},
  ],
};

const categories = [
  {'id': 2, 'key': 'Food', 'name': 'Food', 'color': '#4CAF50', 'icon': 'Utensils'},
  {'id': 17, 'key': 'Other', 'name': 'Other', 'color': '#9E9E9E', 'icon': 'MoreHorizontal'},
  {'id': 1001, 'key': null, 'name': 'Board games', 'color': '#123456', 'icon': 'Dices'},
];

class FakeSession extends Session {
  FakeSession({this.failures = 0, this.empty = false, this.spending = true, this.failCategories = false});

  int failures;
  final bool empty;
  final bool spending;
  final bool failCategories;

  @override
  Future<dynamic> get(String path) async {
    if (failures > 0) {
      failures--;
      throw const ApiException(ApiErrorKind.unreachable);
    }
    return switch (path) {
      '/api/pocket' => empty ? [] : pockets,
      '/api/categories' => failCategories ? throw const ApiException(ApiErrorKind.unreachable) : categories,
      '/api/analytics/overview' => overview(spending: spending),
      _ => throw StateError(path),
    };
  }
}

Future<void> pump(
  WidgetTester tester,
  Session session, {
  Brightness brightness = Brightness.light,
  double scale = 1,
  double height = 667,
}) async {
  tester.view.physicalSize = Size(375, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: DashboardPage(session: session)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no overflow in light and dark at both text scales, scrolled or tall', (tester) async {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.5]) {
        for (final spending in [true, false]) {
          final reason = '$brightness $scale $spending';
          await pump(tester, FakeSession(spending: spending), brightness: brightness, scale: scale);
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: reason);
          await pump(tester, FakeSession(spending: spending), brightness: brightness, scale: scale, height: 2400);
          expect(find.text('Expenses trend'), findsOneWidget, reason: reason);
          expect(find.text('No expenses yet'), spending ? findsNothing : findsNWidgets(2), reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
    }
  });

  testWidgets('pockets are sorted by balance and paged', (tester) async {
    await pump(tester, FakeSession(), height: 2400);
    expect(find.text('€ 123456789190.54'), findsOneWidget);
    expect(find.text(longName), findsOneWidget);
    expect(find.text('€-12.30'), findsNothing);
    expect(find.text('Fourth'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Next Page'));
    await tester.pumpAndSettle();
    expect(find.text('Fourth'), findsOneWidget);
    expect(find.text('€-12.30'), findsOneWidget);
  });

  testWidgets('the donut shows system, custom and unknown categories', (tester) async {
    await pump(tester, FakeSession(), height: 2400);
    final donut = tester.widget<CategoryDonutCard>(find.byType(CategoryDonutCard));
    expect(donut.categories.map((e) => (e.category.name, e.category.color, e.total)), [
      ('Food', const Color(0xFF4CAF50), -200.0),
      ('Board games', const Color(0xFF123456), -100.0),
      ('Other', const Color(0xFF9E9E9E), -21.5),
    ]);
  });

  testWidgets('categories that fail to load show the error state', (tester) async {
    await pump(tester, FakeSession(failCategories: true));
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    expect(find.text('Total balance'), findsNothing);
  });

  testWidgets('chart has a summary and a touch shows one day only', (tester) async {
    await pump(tester, FakeSession(), height: 2400);
    expect(find.bySemanticsLabel('Expenses trend: this month €321.50, last month €200.00'), findsOneWidget);

    final chart = find.byType(LineChart);
    List<ShowingTooltipIndicators> tooltips() => tester.widget<LineChart>(chart).data.showingTooltipIndicators;
    final box = tester.getRect(chart);
    // Day 10 has a point in both months.
    final gesture = await tester.startGesture(Offset(box.left + box.width * 9 / 30, box.center.dy));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tooltips().single.showingSpots.map((s) => (s.barIndex, s.x)), [(0, 10.0), (1, 10.0)]);
    // Day 2 only has this month: last month's nearest point must not show up.
    await gesture.moveTo(Offset(box.left + box.width / 30, box.center.dy));
    await tester.pump();
    expect(tooltips().single.showingSpots.map((s) => (s.barIndex, s.x)), [(1, 2.0)]);
    // Day 5 only has last month, but this month's curve is drawn through it.
    await gesture.moveTo(Offset(box.left + box.width * 4 / 30, box.center.dy));
    await tester.pump();
    expect(tooltips().single.showingSpots.map((s) => (s.barIndex, s.x)), [(0, 5.0)]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tooltips(), isEmpty);
  });

  testWidgets('empty state without pockets', (tester) async {
    await pump(tester, FakeSession(empty: true), scale: 1.5);
    expect(find.text('No pockets yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unreachable server, then Try again loads the data', (tester) async {
    await pump(tester, FakeSession(failures: 3));
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Total balance'), findsOneWidget);
  });

  testWidgets('shows the saved data with its date when the server is unreachable', (tester) async {
    await pump(tester, OfflineSession());
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline · Updated 3 Dec 2020, 18:20'), findsOneWidget);
    expect(find.text('Total balance'), findsOneWidget);
  });
}

class OfflineSession extends FakeSession {
  final _server = FakeSession();

  @override
  Future<dynamic> get(String path) async => throw const ApiException(ApiErrorKind.unreachable);

  @override
  Future<({dynamic data, DateTime savedAt})?> saved(String path) async =>
      (data: await _server.get(path), savedAt: DateTime(2020, 12, 3, 18, 20));
}
