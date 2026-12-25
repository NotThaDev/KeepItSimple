import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/theme.dart';
import 'package:keepitsimple/widgets/amount_chip.dart';
import 'package:keepitsimple/widgets/app_button.dart';
import 'package:keepitsimple/widgets/app_card.dart';
import 'package:keepitsimple/widgets/app_header.dart';
import 'package:keepitsimple/widgets/bottom_nav.dart';
import 'package:keepitsimple/models/category.dart';
import 'package:keepitsimple/widgets/category_donut_card.dart';
import 'package:keepitsimple/widgets/empty_state.dart';
import 'package:keepitsimple/widgets/pager.dart';
import 'package:keepitsimple/widgets/progress_bar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pumpAt(
  WidgetTester tester,
  Brightness brightness,
  Widget child,
) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(brightness),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    final mode = brightness.name;

    testWidgets('AppCard renders ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        AppCard(
          title: 'Balance',
          value: '€1,234.00',
          icon: LucideIcons.wallet,
          child: const Text('body'),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('€1,234.00'), findsOneWidget);
    });

    testWidgets('EmptyWidgetState renders ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        const EmptyWidgetState(title: 'Nothing', description: 'Add one'),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Nothing'), findsOneWidget);
    });

    testWidgets('EmptyStateCard renders ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        EmptyStateCard(
          title: 'No pockets',
          description: 'Create your first pocket',
          actionText: 'Create',
          onAction: () {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Create'), findsOneWidget);
    });

    testWidgets('AppIconButton renders ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        AppIconButton(icon: LucideIcons.chevronLeft, onPressed: () {}, label: 'Back'),
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
    });

    testWidgets('AmountChip renders long text ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        const SizedBox(
          width: 120,
          child: AmountChip('€9,999,999,999.00 a very long pocket name here'),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppProgress renders and clamps ($mode)', (tester) async {
      await pumpAt(tester, brightness, const AppProgress(value: 250));
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppHeader renders ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        AppHeader(
          title: 'Dashboard with a very long title that must be ellipsized',
          trailing: const CircleAvatar(radius: 16),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppBottomNav renders and selects ($mode)', (tester) async {
      var selected = -1;
      await pumpAt(
        tester,
        brightness,
        AppBottomNav(index: 0, onSelect: (i) => selected = i),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Pockets'));
      expect(selected, 2);
    });

    testWidgets('CategoryDonutCard shows empty state ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        const CategoryDonutCard(categories: [], currency: 'EUR'),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('No expenses yet'), findsOneWidget);
      expect(find.byType(PieChart), findsNothing);
    });

    testWidgets('CategoryDonutCard draws the donut ($mode)', (tester) async {
      await pumpAt(
        tester,
        brightness,
        const CategoryDonutCard(
          categories: [
            (category: Category(id: 1, key: 'Food', name: 'Food', color: Color(0xFF4CAF50), icon: ''), total: -100),
            (category: Category(id: 1, key: 'Rent', name: 'Rent', color: Color(0xFF9A3412), icon: ''), total: 0),
            (category: Category(id: 1, key: 'RentalIncome', name: 'RentalIncome', color: Color(0xFF475569), icon: ''), total: 50),
          ],
          currency: 'EUR',
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(PieChart), findsOneWidget);
      expect(find.text('€150'), findsOneWidget);
    });
  }

  testWidgets('donut runs counterclockwise from the right, like the web, and names the tapped slice', (tester) async {
    await pumpAt(
      tester,
      Brightness.light,
      const CategoryDonutCard(
        categories: [
          (category: Category(id: 1, key: 'Food', name: 'Food', color: Color(0xFF4CAF50), icon: ''), total: -100),
          (category: Category(id: 2, key: 'Rent', name: 'Rent', color: Color(0xFF9A3412), icon: ''), total: -50),
        ],
        currency: 'EUR',
      ),
    );
    final center = tester.getCenter(find.byType(PieChart));
    await tester.tapAt(center + const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    await tester.tapAt(center + const Offset(45, 78));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsOneWidget);
  });

  testWidgets('PagedList changes page', (tester) async {
    final items = List.generate(25, (i) => i);
    await pumpAt(
      tester,
      Brightness.light,
      PagedList<int>(
        items: items,
        pageSize: 10,
        itemBuilder: (context, item) => Text('item $item'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('item 0'), findsOneWidget);
    expect(find.text('item 10'), findsNothing);

    await tester.tap(find.byType(AppIconButton).last);
    await tester.pump();
    expect(find.text('item 0'), findsNothing);
    expect(find.text('item 10'), findsOneWidget);
  });

  testWidgets('PagedList hides pager when items fit one page', (tester) async {
    await pumpAt(
      tester,
      Brightness.dark,
      PagedList<int>(
        items: const [1, 2],
        pageSize: 10,
        itemBuilder: (context, item) => Text('row $item'),
      ),
    );
    expect(find.byType(AppIconButton), findsNothing);
  });
}
