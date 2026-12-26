import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/models/user.dart';
import 'package:keepitsimple/pages/home_page.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/app_header.dart';
import 'package:material_ui/material_ui.dart';

class FakeSession extends Session {
  int logoutCalls = 0;

  @override
  Uri? get server => null;

  @override
  User? get user => const User(id: '1', userName: 'davide', email: 'davide@example.com');

  @override
  bool get isLoggedIn => true;

  @override
  Future<void> login(Uri server, String username, String password) async {}

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
}

Future<void> pumpHome(WidgetTester tester, FakeSession session, {Brightness brightness = Brightness.light, double textScale = 1}) async {
  tester.view.physicalSize = const Size(375, 667);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: HomePage(session: session),
    ),
  );
}

Finder headerTitle(String title) => find.descendant(of: find.byType(AppHeader), matching: find.text(title));

void main() {
  testWidgets('bottom nav tabs switch the header title', (tester) async {
    await pumpHome(tester, FakeSession());
    expect(headerTitle('Dashboard'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await tester.pump();
    expect(headerTitle('Analytics'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pockets'));
    await tester.pump();
    expect(headerTitle('Pockets'), findsOneWidget);
  });

  testWidgets('log out from the user menu calls session.logout', (tester) async {
    final session = FakeSession();
    await pumpHome(tester, session);

    await tester.tap(find.byTooltip('Open user menu'));
    await tester.pumpAndSettle();
    expect(find.text('davide@example.com'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(session.logoutCalls, 1);
  });

  testWidgets('home renders in light and dark, normal and 1.5 text scale without overflow', (tester) async {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.5]) {
        await pumpHome(tester, FakeSession(), brightness: brightness, textScale: scale);
        expect(tester.takeException(), isNull, reason: '$brightness $scale');
      }
    }
  });
}
