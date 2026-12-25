import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/pages/pockets_page.dart';
import 'package:keepitsimple/theme.dart';
import 'package:material_ui/material_ui.dart';

const longName = 'Holiday fund for a very long trip across many faraway countries';

class FakeSession extends Session {
  FakeSession({this.failures = 0, this.empty = false});

  int failures;
  final bool empty;

  @override
  Future<dynamic> get(String path) async {
    expect(path, '/api/pocket');
    if (failures > 0) {
      failures--;
      throw const ApiException(ApiErrorKind.unreachable);
    }
    if (empty) return [];
    return [
      for (final (i, (name, balance)) in [
        ('', 4000.456),
        (longName, 123456789012.34),
        ('Cash', 40),
        ('Fourth', 30),
        ('Old card', -12.3),
      ].indexed)
        {'id': i, 'name': name, 'balance': balance, 'currency': 'EUR', 'transactions': []},
    ];
  }
}

Future<void> pump(WidgetTester tester, Session session, {Brightness brightness = Brightness.light, double scale = 1}) async {
  tester.view.physicalSize = const Size(375, 667);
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
      home: Scaffold(body: PocketsPage(session: session)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cards render in light and dark at both text scales without overflow', (tester) async {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.5]) {
        await pump(tester, FakeSession(), brightness: brightness, scale: scale);
        expect(find.text('Pocket'), findsOneWidget);
        expect(find.text('4000.46 €'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('-12.30 €'), 200);
        expect(tester.takeException(), isNull, reason: '$brightness $scale');
      }
    }
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, FakeSession(empty: true), scale: 1.5);
    expect(find.text('No pockets yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unreachable server, then Try again loads the data', (tester) async {
    await pump(tester, FakeSession(failures: 1));
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Cash'), findsOneWidget);
  });
}
