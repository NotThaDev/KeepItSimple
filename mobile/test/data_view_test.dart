import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/data_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Future<String> Function() load) => tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: DataView<String>(load: load, builder: (_, data) => Text(data))),
    ),
  );

  testWidgets('shows the error, then the data after Try again', (tester) async {
    var calls = 0;
    await pump(tester, () async => calls++ == 0 ? throw const ApiException(ApiErrorKind.unreachable) : 'loaded');
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('loaded'), findsOneWidget);
  });

  testWidgets('a failed reload keeps the data and says so', (tester) async {
    var calls = 0;
    await pump(tester, () async => calls++ == 0 ? 'loaded' : throw const ApiException(ApiErrorKind.unreachable));
    await tester.pumpAndSettle();
    await tester.drag(find.text('loaded'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('loaded'), findsOneWidget);
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
  });

  testWidgets('unreadable data is an error, not a crash', (tester) async {
    await pump(tester, () async => throw TypeError());
    await tester.pumpAndSettle();
    expect(find.textContaining('may need an update'), findsOneWidget);
  });
}
