import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/format.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/data_view.dart';
import 'package:material_ui/material_ui.dart';

// Real database I/O does not complete under fake time, so both sources are faked.
class FakeSession extends Session {
  FakeSession({required this.onGet, this.onSaved});

  Future<dynamic> Function(String path) onGet;
  Future<({dynamic data, DateTime savedAt})?> Function(String path)? onSaved;
  int gets = 0;

  @override
  Future<dynamic> get(String path) {
    gets++;
    return onGet(path);
  }

  @override
  Future<({dynamic data, DateTime savedAt})?> saved(String path) async => onSaved?.call(path);
}

const unreachable = ApiException(ApiErrorKind.unreachable);
final older = DateTime(2020, 12, 3, 18, 20);
final newer = DateTime(2021, 5, 6, 7, 8);

void main() {
  Future<String> one(Fetch get) async => await get('/a') as String;
  Future<String> two(Fetch get) async => (await Future.wait([get('/a'), get('/b')])).join(' ');

  Future<void> pump(WidgetTester tester, FakeSession session, [Future<String> Function(Fetch get)? load]) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(
            body: DataView<String>(session: session, load: load ?? one, builder: (_, data) => Text(data)),
          ),
        ),
      );

  testWidgets('shows the error, then the data after Try again', (tester) async {
    final session = FakeSession(onGet: (_) async => throw unreachable);
    await pump(tester, session);
    await tester.pumpAndSettle();
    expect(
      find.text('Cannot reach the server, and this page has no saved data yet. Check your Wi-Fi or VPN.'),
      findsOneWidget,
    );
    session.onGet = (_) async => 'loaded';
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('loaded'), findsOneWidget);
  });

  testWidgets('a failed reload keeps the data and says so', (tester) async {
    final session = FakeSession(onGet: (_) async => 'loaded');
    await pump(tester, session);
    await tester.pumpAndSettle();
    session.onGet = (_) async => throw unreachable;
    await tester.drag(find.text('loaded'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(session.gets, 2);
    expect(find.text('loaded'), findsOneWidget);
    expect(find.textContaining('Offline · Updated '), findsOneWidget);
  });

  testWidgets('unreadable data is an error, not a crash', (tester) async {
    await pump(tester, FakeSession(onGet: (_) async => 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('may need an update'), findsOneWidget);
  });

  testWidgets('saved data is shown first, then replaced by fresh data', (tester) async {
    final answer = Completer<String>();
    await pump(tester, FakeSession(onGet: (_) => answer.future, onSaved: (_) async => (data: 'old', savedAt: older)));
    await tester.pump();
    expect(find.text('old'), findsOneWidget);
    answer.complete('fresh');
    await tester.pumpAndSettle();
    expect(find.text('fresh'), findsOneWidget);
    expect(find.textContaining('Updated'), findsNothing);
  });

  testWidgets('offline keeps the saved data and shows the oldest time', (tester) async {
    await pump(
      tester,
      FakeSession(
        onGet: (_) async => throw unreachable,
        onSaved: (path) async => (data: path, savedAt: path == '/a' ? newer : older),
      ),
      two,
    );
    await tester.pumpAndSettle();
    expect(find.text('/a /b'), findsOneWidget);
    expect(find.text('Offline · Updated ${formatUpdated(older)}'), findsOneWidget);
  });

  testWidgets('another failure keeps the saved data and its own message', (tester) async {
    await pump(
      tester,
      FakeSession(
        onGet: (_) async => throw const ApiException(ApiErrorKind.rejected, status: 400),
        onSaved: (_) async => (data: 'old', savedAt: older),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('The server refused the request. Try again later. · Updated ${formatUpdated(older)}'),
      findsOneWidget,
    );
  });

  testWidgets('one path without saved data means no saved data', (tester) async {
    await pump(
      tester,
      FakeSession(
        onGet: (_) async => throw unreachable,
        onSaved: (path) async => path == '/a' ? (data: 'old', savedAt: older) : null,
      ),
      two,
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load data'), findsOneWidget);
  });

  testWidgets('unreadable saved data falls back to the server', (tester) async {
    await pump(tester, FakeSession(onGet: (_) async => 'fresh', onSaved: (_) async => (data: 1, savedAt: older)));
    await tester.pumpAndSettle();
    expect(find.text('fresh'), findsOneWidget);
  });

  testWidgets('a slow saved read does not override fresh data, resume included', (tester) async {
    final saved = Completer<({dynamic data, DateTime savedAt})>();
    final session = FakeSession(onGet: (_) async => 'fresh', onSaved: (_) => saved.future);
    await pump(tester, session);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    saved.complete((data: 'old', savedAt: older));
    await tester.pumpAndSettle();
    expect(find.text('fresh'), findsOneWidget);
    // The first load, then the one asked for by the resume.
    expect(session.gets, 2);
  });

  testWidgets('resume refreshes once, also when asked again while running', (tester) async {
    final session = FakeSession(onGet: (_) async => 'first');
    await pump(tester, session);
    await tester.pumpAndSettle();
    final answer = Completer<String>();
    session.onGet = (_) => answer.future;
    for (var i = 0; i < 2; i++) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
    await tester.pump();
    expect(session.gets, 2);
    answer.complete('second');
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('saved data shows its date while the server is slow to answer', (tester) async {
    final answer = Completer<dynamic>();
    final saved = DateTime(2020, 12, 3, 18, 20);
    await pump(tester, FakeSession(onGet: (_) => answer.future, onSaved: (_) async => (data: 'old', savedAt: saved)));
    await tester.pump();
    expect(find.text('old'), findsOneWidget);
    expect(find.textContaining('Updated'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Connecting · Updated 3 Dec 2020, 18:20'), findsOneWidget);
    answer.complete('fresh');
    await tester.pumpAndSettle();
    expect(find.text('fresh'), findsOneWidget);
    expect(find.textContaining('Updated'), findsNothing);
  });

  testWidgets('coming back asks again when the request from before the pause fails', (tester) async {
    final first = Completer<dynamic>();
    var calls = 0;
    await pump(tester, FakeSession(onGet: (_) => ++calls == 1 ? first.future : Future.value('fresh')));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    first.completeError(unreachable);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('fresh'), findsOneWidget);
  });
}
