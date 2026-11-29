import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lucent/widgets/controls.dart';

import 'helpers.dart';

void main() {
  testWidgets("Budgets edit keeps next month's plan", (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final cur = store.currentMonth;
    final next = DateTime(cur.year, cur.month + 1);
    await tester.runAsync(() async {
      await store.setBase(food.id, 5000);
      await store.setMonthAmount(food.id, next, 3000);
    });
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.text('Food'));
    await tester.enterText(find.byKey(const Key('amount-field')), '6000');
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));

    expect(store.limits[food.id], 6000);
    final plan = (await tester.runAsync(() => store.monthPlan(next)))!;
    final row = plan.expense.firstWhere((r) => r.category.id == food.id);
    expect(row.amount, 3000);
    expect(row.own, isTrue);
  });

  testWidgets('Only this month from Budgets', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    await tester.runAsync(() => store.setBase(food.id, 6000));
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.byKey(const Key('only-month')));
    await tester.enterText(find.byKey(const Key('amount-field')), '100');
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(store.limits[food.id], 100);
    expect(store.bases[food.id], 6000);

    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(
      tester,
      find.widgetWithText(LucentButton, 'Use usual (K 6,000)'),
    );
    expect(store.limits[food.id], 6000);
  });

  testWidgets('warning before replacing a later change', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final cur = store.currentMonth;
    await tester.runAsync(
      () =>
          store.setBase(food.id, 7000, from: DateTime(cur.year, cur.month + 3)),
    );
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.text('Food'));
    expect(
      find.textContaining('This replaces the change to K 7,000 planned from '),
      findsOneWidget,
    );
  });

  testWidgets('warning counts every later change', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final cur = store.currentMonth;
    DateTime m(int n) => DateTime(cur.year, cur.month + n);
    await tester.runAsync(() async {
      await store.setBase(food.id, 5000);
      await store.setBase(food.id, 7000, from: m(3));
      await store.setBase(food.id, 8000, from: m(6));
    });
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.text('Food'));
    expect(
      find.text(
        'This replaces 2 changes planned from '
        '${DateFormat('MMMM yyyy').format(m(3))} on.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('unchanged Save on Budgets keeps a month-only amount', (
    tester,
  ) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    await tester.runAsync(() async {
      await store.setBase(food.id, 6000);
      await store.setMonthAmount(food.id, store.currentMonth, 100);
    });
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(store.limits[food.id], 100);
    expect(store.bases[food.id], 6000);
    expect(store.ownThisMonth, contains(food.id));
  });

  testWidgets('category box warns only when something would be replaced', (
    tester,
  ) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final cur = store.currentMonth;
    await tester.runAsync(() async {
      await store.setBase(food.id, 5000);
      await store.setBase(
        food.id,
        7000,
        from: DateTime(cur.year, cur.month + 3),
      );
    });
    await tester.pumpAndSettle();

    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Categories'));
    await tapAndSettle(tester, find.text('Food'));
    expect(find.textContaining('This replaces'), findsNothing);
    await tester.enterText(find.byKey(const Key('category-limit')), '6000');
    await tester.pumpAndSettle();
    expect(find.textContaining('This replaces'), findsOneWidget);
  });

  testWidgets('Plan ahead opens the Plan screen', (tester) async {
    await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Plan')),
      findsOneWidget,
    );
  });
}
