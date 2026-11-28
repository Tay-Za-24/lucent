import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';

import 'helpers.dart';

String monthName(DateTime m) => DateFormat('MMMM yyyy').format(m);

Finder inKey(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(RichText));

String textOf(WidgetTester tester, String key) {
  final w = tester.widget(find.byKey(Key(key)));
  if (w is Text) return w.data ?? w.textSpan!.toPlainText();
  return tester.widget<RichText>(inKey(key).first).text.toPlainText();
}

Future<void> openPlan(WidgetTester tester) async {
  await tapAndSettle(tester, nav('Budgets'));
  await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
}

void main() {
  testWidgets('plan next month and see totals', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() async {
      await store.addCategory('Rent', Kind.expense, 2);
      await store.setGoal(const SavingsGoal(GoalKind.amount, 200000));
    });
    await tester.pumpAndSettle();
    final cur = store.currentMonth;
    final next = DateTime(cur.year, cur.month + 1);

    await openPlan(tester);
    expect(find.text(monthName(next)), findsOneWidget);

    await tapAndSettle(tester, find.text('Salary'));
    await tester.enterText(find.byKey(const Key('amount-field')), '1200000');
    await tapAndSettle(tester, find.byKey(const Key('usual-from')));
    await tapAndSettle(tester, find.text('Save'));

    await tapAndSettle(tester, find.text('Rent'));
    await tester.enterText(find.byKey(const Key('amount-field')), '450000');
    await tapAndSettle(tester, find.byKey(const Key('usual-from')));
    await tapAndSettle(tester, find.text('Save'));

    await tapAndSettle(tester, find.text('Food'));
    await tester.enterText(find.byKey(const Key('amount-field')), '200000');
    await tapAndSettle(tester, find.text('Save'));

    expect(textOf(tester, 'plan-expected-in'), 'K 1,200,000');
    expect(textOf(tester, 'plan-planned-out'), 'K 650,000');
    expect(textOf(tester, 'plan-left-to-save'), 'K 550,000');
    expect(textOf(tester, 'plan-goal-status'), 'On track');
    expect(
      find.descendant(of: find.widgetWithText(ListTile, 'Food'), matching: find.text('this month')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.widgetWithText(ListTile, 'Rent'), matching: find.text('usual')),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    expect(store.limits[food.id], isNull);
  });

  testWidgets('month switcher stays within range', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final cur = store.currentMonth;
    await openPlan(tester);

    IconButton btn(String tip) =>
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, tip == 'Previous month' ? Icons.chevron_left : Icons.chevron_right));
    expect(find.byTooltip('Previous month'), findsOneWidget);
    expect(btn('Previous month').onPressed, isNotNull);

    await tapAndSettle(tester, find.byTooltip('Previous month'));
    expect(find.text(monthName(cur)), findsOneWidget);
    expect(btn('Previous month').onPressed, isNull);

    for (var i = 0; i < 12; i++) {
      await tapAndSettle(tester, find.byTooltip('Next month'));
    }
    expect(find.text(monthName(DateTime(cur.year, cur.month + 12))), findsOneWidget);
    expect(btn('Next month').onPressed, isNull);
  });

  testWidgets('percent goal without income', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() => store.setGoal(const SavingsGoal(GoalKind.percent, 20)));
    await tester.pumpAndSettle();
    await openPlan(tester);
    expect(textOf(tester, 'plan-goal-status'), 'Needs expected income');
  });
}
