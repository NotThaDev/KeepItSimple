import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/pages/analytics_page.dart';
import 'package:keepitsimple/theme.dart';
import 'package:material_ui/material_ui.dart';

class FakeSession extends Session {
  final paths = <String>[];
  final held = <String, Completer<dynamic>>{};
  bool fail = false;
  bool failCategories = false;

  @override
  Future<dynamic> get(String path) async {
    if (path == '/api/categories') {
      if (fail || failCategories) throw const ApiException(ApiErrorKind.unreachable);
      return [
        {'id': 1, 'key': 'Salary', 'name': 'Salary', 'color': '#22C55E', 'icon': 'Tag'},
        {'id': 7, 'key': 'RentalIncome', 'name': 'Rental Income', 'color': '#F59E0B', 'icon': 'Tag'},
        {'id': 1001, 'key': null, 'name': 'Etsy shop', 'color': '#EC4899', 'icon': 'Tag'},
      ];
    }
    paths.add(path);
    if (fail) throw const ApiException(ApiErrorKind.unreachable);
    if (held[path] case final completer?) return completer.future;
    return answer(path);
  }

  static Map<String, dynamic> answer(String path) => switch (path.split('?').first) {
    '/api/analytics/income' => {'totalMonthlyIncome': 111, 'previousMonthIncome': 100},
    '/api/analytics/expense' => {'totalMonthlyExpenses': 222},
    _ => {'leftOver': 333, 'currency': 'USD'},
  };
}

Future<void> pump(WidgetTester tester, Session session, {DateTime Function()? now, double scale = 1}) async {
  tester.view.physicalSize = const Size(375, 667);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: AnalyticsPage(session: session, now: now ?? () => DateTime(2026, 3, 15)),
      ),
    ),
  );
}

Future<void> choose(WidgetTester tester, String selector, String item) async {
  // No pumpAndSettle: a held answer leaves the spinner running.
  Future<void> wait() async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  await tester.tap(find.byTooltip(selector));
  await wait();
  await tester.tap(find.text(item).last);
  await wait();
}

void main() {
  testWidgets('changing view and month requests the right path', (tester) async {
    final session = FakeSession();
    await pump(tester, session);
    await tester.pumpAndSettle();
    expect(session.paths, ['/api/analytics/income?month=3']);
    expect(find.text('€111.00'), findsOneWidget);
    expect(find.text('€11.00 vs last month'), findsOneWidget);

    await choose(tester, 'Select view', 'Expense Analytics');
    expect(session.paths.last, '/api/analytics/expense?month=3');
    expect(find.text('€222.00'), findsWidgets);

    await choose(tester, 'Select month', 'January');
    expect(session.paths.last, '/api/analytics/expense?month=1');

    await choose(tester, 'Select view', 'Saving Analytics');
    expect(session.paths.last, '/api/analytics/saving?month=1');
    expect(find.text(r'$333.00'), findsWidgets);
  });

  testWidgets('a slow answer for an old selection never shows', (tester) async {
    final session = FakeSession();
    final slow = Completer<dynamic>();
    session.held['/api/analytics/income?month=3'] = slow;
    await pump(tester, session);
    await choose(tester, 'Select view', 'Expense Analytics');
    slow.complete(FakeSession.answer('/api/analytics/income'));
    await tester.pumpAndSettle();
    expect(find.text('€111.00'), findsNothing);
    expect(find.text('€222.00'), findsWidgets);
  });

  testWidgets('error state, then Try again', (tester) async {
    final session = FakeSession()..fail = true;
    await pump(tester, session);
    await tester.pumpAndSettle();
    expect(find.text('Could not load data'), findsOneWidget);

    session.fail = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('€111.00'), findsOneWidget);
  });

  testWidgets('a failing category request shows the error state', (tester) async {
    await pump(tester, FakeSession()..failCategories = true);
    await tester.pumpAndSettle();
    expect(find.text('Could not load data'), findsOneWidget);
  });

  testWidgets('only months up to now are offered', (tester) async {
    await pump(tester, FakeSession(), scale: 1.5);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Select month'));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);
    expect(find.text('March'), findsWidgets);
    expect(find.text('April'), findsNothing);
  });

  testWidgets('after New Year the current month is used', (tester) async {
    var today = DateTime(2026, 12, 31);
    final session = FakeSession();
    await pump(tester, session, now: () => today);
    await tester.pumpAndSettle();
    today = DateTime(2027, 1, 1);
    await choose(tester, 'Select view', 'Expense Analytics');
    expect(session.paths.last, '/api/analytics/expense?month=1');
  });

  testWidgets('coming back after New Year loads the current month', (tester) async {
    var today = DateTime(2026, 12, 31);
    final session = FakeSession();
    await pump(tester, session, now: () => today);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    today = DateTime(2027, 1, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    // The December page also refreshes on resume, just before January replaces it.
    expect(session.paths.last, '/api/analytics/income?month=1');
    expect(find.text('January'), findsOneWidget);
  });
}
