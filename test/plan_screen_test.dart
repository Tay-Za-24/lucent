import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/screens/plan.dart';
import 'package:lucent/widgets/controls.dart';

import 'helpers.dart';

String monthName(DateTime m) => DateFormat('MMMM yyyy').format(m);

Finder inKey(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(RichText));

String textOf(WidgetTester tester, String key) {
  final w = tester.widget(find.byKey(Key(key)));
  if (w is Text) return w.data ?? w.textSpan!.toPlainText();
  return tester.widget<RichText>(inKey(key).first).text.toPlainText();
}

/// The tappable row of the category named [name] on the Plan screen.
Finder planRow(String name) => find.ancestor(
  of: find.text(name),
  matching: find.byWidgetPredicate((w) => w is InkWell && w.onTap != null),
);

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
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));

    await tapAndSettle(tester, find.text('Rent'));
    await tester.enterText(find.byKey(const Key('amount-field')), '450000');
    await tapAndSettle(tester, find.byKey(const Key('usual-from')));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));

    await tapAndSettle(tester, find.text('Food'));
    await tester.enterText(find.byKey(const Key('amount-field')), '200000');
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));

    expect(textOf(tester, 'plan-expected-in'), 'K 1,200,000');
    expect(textOf(tester, 'plan-planned-out'), 'K 650,000');
    expect(textOf(tester, 'plan-left-to-save'), 'K 550,000');
    expect(textOf(tester, 'plan-goal-status'), 'On track');
    expect(
      find.descendant(of: planRow('Food'), matching: find.text('THIS MONTH')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: planRow('Rent'), matching: find.text('USUAL')),
      findsOneWidget,
    );

    await tapAndSettle(tester, find.byTooltip('Back'));
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    expect(store.limits[food.id], isNull);
  });

  testWidgets('month switcher stays within range', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final cur = store.currentMonth;
    await openPlan(tester);

    final handle = tester.ensureSemantics();
    bool enabled(String tip) {
      final state = tester
          .getSemantics(find.bySemanticsLabel(tip))
          .getSemanticsData()
          .flagsCollection
          .isEnabled;
      expect(state, isNot(Tristate.none));
      return state == Tristate.isTrue;
    }
    expect(find.byTooltip('Previous month'), findsOneWidget);
    expect(enabled('Previous month'), isTrue);

    await tapAndSettle(tester, find.byTooltip('Previous month'));
    expect(find.text(monthName(cur)), findsOneWidget);
    expect(enabled('Previous month'), isFalse);

    for (var i = 0; i < 12; i++) {
      await tapAndSettle(tester, find.byTooltip('Next month'));
    }
    expect(
      find.text(monthName(DateTime(cur.year, cur.month + 12))),
      findsOneWidget,
    );
    expect(enabled('Next month'), isFalse);
    handle.dispose();
  });

  test('clampPlanMonth keeps the month within the planning range', () {
    final cur = DateTime(2026, 11);
    expect(clampPlanMonth(DateTime(2026, 9), cur), cur);
    expect(clampPlanMonth(DateTime(2028, 3), cur), DateTime(2027, 11));
    expect(clampPlanMonth(DateTime(2027, 2), cur), DateTime(2027, 2));
    expect(clampPlanMonth(cur, cur), cur);
  });

  testWidgets('saving an unchanged usual amount keeps it usual', (
    tester,
  ) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    await tester.runAsync(() => store.setBase(food.id, 5000));
    await tester.pumpAndSettle();
    await openPlan(tester);

    Finder tag(String t) =>
        find.descendant(of: planRow('Food'), matching: find.text(t));
    expect(tag('USUAL'), findsOneWidget);
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(tag('USUAL'), findsOneWidget);
    expect(tag('THIS MONTH'), findsNothing);
  });

  testWidgets('a usual amount can be turned back into this month only', (
    tester,
  ) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final salary = store.categories.firstWhere((c) => c.name == 'Salary');
    await openPlan(tester);

    Finder tag(String name, String t) =>
        find.descendant(of: planRow(name), matching: find.text(t));

    for (final name in ['Food', 'Salary']) {
      await tapAndSettle(tester, find.text(name));
      await tester.enterText(find.byKey(const Key('amount-field')), '5000');
      await tapAndSettle(tester, find.byKey(const Key('usual-from')));
      await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
      expect(tag(name, 'USUAL'), findsOneWidget);

      // The dialog opens on the row's current choice: Usual.
      await tapAndSettle(tester, find.text(name));
      expect(
        tester
            .widget<ChoiceSegments<bool>>(find.byType(ChoiceSegments<bool>))
            .value,
        isTrue,
      );
      await tapAndSettle(tester, find.byKey(const Key('only-month')));
      await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
      expect(tag(name, 'THIS MONTH'), findsOneWidget);
      expect(tag(name, 'USUAL'), findsNothing);
    }

    final cur = store.currentMonth;
    final next = DateTime(cur.year, cur.month + 1);
    final plan = (await tester.runAsync(() => store.monthPlan(next)))!;
    for (final r in [...plan.income, ...plan.expense]) {
      if (r.category.id == food.id || r.category.id == salary.id) {
        expect(r.own, isTrue);
        expect(r.amount, 5000);
      }
    }
  });

  testWidgets('percent goal without income', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(
      () => store.setGoal(const SavingsGoal(GoalKind.percent, 20)),
    );
    await tester.pumpAndSettle();
    await openPlan(tester);
    expect(textOf(tester, 'plan-goal-status'), 'Needs expected income');
  });
}
