import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/models/user.dart';
import 'package:keepitsimple/pages/login_page.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/notice.dart';
import 'package:material_ui/material_ui.dart';

class FakeSession extends Session {
  FakeSession({this.onLogin});

  Future<void> Function(Uri server, String username, String password)? onLogin;
  final logins = <(Uri, String, String)>[];

  @override
  Uri? get server => null;

  @override
  User? get user => null;

  @override
  bool get isLoggedIn => false;

  @override
  Future<void> login(Uri server, String username, String password) async {
    logins.add((server, username, password));
    await onLogin?.call(server, username, password);
  }

  @override
  Future<void> logout() async {}
}

Future<void> pumpLogin(WidgetTester tester, FakeSession session, {Brightness brightness = Brightness.light, double textScale = 1}) async {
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
      home: LoginPage(session: session),
    ),
  );
}

Future<void> fill(WidgetTester tester, {String server = 'https://example.com', String username = 'davide', String password = 'secret'}) async {
  await tester.enterText(find.byType(TextField).at(0), server);
  await tester.enterText(find.byType(TextField).at(1), username);
  await tester.enterText(find.byType(TextField).at(2), password);
  await tester.pump();
}

Future<void> tapLogin(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Log in');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('HTTP warning shows only for http addresses', (tester) async {
    final session = FakeSession();
    await pumpLogin(tester, session);
    final warning = find.textContaining('This address is not HTTPS');

    expect(warning, findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'http://192.168.1.10:3000');
    await tester.pump();
    expect(warning, findsOneWidget);
    expect(find.byType(Notice), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'https://example.com');
    await tester.pump();
    expect(warning, findsNothing);

    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.pump();
    expect(warning, findsNothing);
  });

  testWidgets('empty fields show three errors and do not log in', (tester) async {
    final session = FakeSession();
    await pumpLogin(tester, session);
    await tapLogin(tester);

    expect(find.text('Enter an address that starts with http:// or https://.'), findsOneWidget);
    expect(find.text('Username is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);
    expect(session.logins, isEmpty);
  });

  testWidgets('login receives the parsed server address', (tester) async {
    final session = FakeSession();
    await pumpLogin(tester, session);
    await fill(tester, server: 'https://example.com:8443/');
    await tapLogin(tester);

    expect(session.logins.single.$1, Uri.parse('https://example.com:8443'));
    expect(session.logins.single.$2, 'davide');
    expect(session.logins.single.$3, 'secret');
  });

  testWidgets('each login failure shows its message', (tester) async {
    const cases = <(LoginFailure, String)>[
      (LoginFailure.wrongCredentials, 'Invalid username or password'),
      (LoginFailure.emailNotConfirmed, 'Confirm your email first, then log in.'),
      (LoginFailure.passwordExpired, 'Your password has expired. Change it in the web app, then log in.'),
      (
        LoginFailure.unreachable,
        'Cannot reach https://example.com. Check your Wi-Fi or VPN, and allow local network access in Settings > Privacy & Security > Local Network.',
      ),
      (LoginFailure.notKeepItSimple, 'No KeepItSimple server at https://example.com. Use the address of the web app.'),
    ];
    for (final (failure, text) in cases) {
      final session = FakeSession(onLogin: (_, _, _) async => throw LoginException(failure));
      await pumpLogin(tester, session);
      await fill(tester);
      await tapLogin(tester);
      await tester.pump();
      expect(find.text(text), findsOneWidget, reason: failure.name);
    }
  });

  testWidgets('unexpected error shows the generic message', (tester) async {
    final session = FakeSession(onLogin: (_, _, _) async => throw StateError('boom'));
    await pumpLogin(tester, session);
    await fill(tester);
    await tapLogin(tester);
    await tester.pump();
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets('lockout follows the clock, disables the button and re-enables it at zero', (tester) async {
    final session = FakeSession(onLogin: (_, _, _) async => throw const LoginException(LoginFailure.locked, retryAfterSeconds: 2));
    await pumpLogin(tester, session);
    await fill(tester);
    await tapLogin(tester);
    expect(find.textContaining('Try again in 0:02.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    // Real time passes but only one timer tick runs, as after returning from the background.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2100)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Try again in'), findsNothing);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('changing the username removes the lockout', (tester) async {
    final session = FakeSession(onLogin: (_, _, _) async => throw const LoginException(LoginFailure.locked, retryAfterSeconds: 60));
    await pumpLogin(tester, session);
    await fill(tester);
    await tapLogin(tester);
    await tester.pump();
    expect(find.textContaining('Try again in 1:00.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), 'other');
    await tester.pump();
    expect(find.textContaining('Try again in'), findsNothing);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Log in')).onPressed, isNotNull);
  });

  testWidgets('renders in light and dark, normal and 1.5 text scale without overflow', (tester) async {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.5]) {
        await pumpLogin(tester, FakeSession(), brightness: brightness, textScale: scale);
        await fill(tester, server: 'http://192.168.1.10:3000');
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$brightness $scale');
      }
    }
  });
}
