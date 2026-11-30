import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/plan.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/widgets/controls.dart';

import 'helpers.dart';

String textOf(WidgetTester tester, String key) {
  final w = tester.widget(find.byKey(Key(key)));
  if (w is Text) return w.data ?? w.textSpan!.toPlainText();
  return tester
      .widget<RichText>(
        find
            .descendant(
              of: find.byKey(Key(key)),
              matching: find.byType(RichText),
            )
            .first,
      )
      .text
      .toPlainText();
}

Future<void> openPlan(WidgetTester tester) async {
  await tapAndSettle(tester, nav('Budgets'));
  await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
}

Future<void> enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
}

String fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

const books = (name: 'Books', amount: 50000);

Category foodOf(AppStore store) =>
    store.categories.firstWhere((c) => c.name == 'Food');

DateTime nextOf(AppStore store) {
  final cur = store.currentMonth;
  return DateTime(cur.year, cur.month + 1);
}

Future<AppStore> setup(WidgetTester tester, {List<BudgetPart>? parts}) async {
  final store = await openApp(tester);
  await onboard(tester);
  if (parts != null) {
    await tester.runAsync(
      () => store.setBase(foodOf(store).id, 200000, parts: parts),
    );
    await tester.pumpAndSettle();
  }
  return store;
}

Future<PlanRow> foodRow(WidgetTester tester, AppStore store, DateTime m) async {
  final plan = (await tester.runAsync(() => store.monthPlan(m)))!;
  return plan.expense.firstWhere((r) => r.category.id == foodOf(store).id);
}

void main() {
  testWidgets('split Food next month', (tester) async {
    final store = await setup(tester);
    final next = nextOf(store);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await enter(tester, 'amount-field', '200000');
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await enter(tester, 'part-name-0', 'Books');
    await enter(tester, 'part-amount-0', '50000');
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await enter(tester, 'part-name-1', 'Snacks');
    await enter(tester, 'part-amount-1', '80000');
    await tester.pump();
    expect(find.text('Not split yet K 70,000'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(TreeList), findsOneWidget);
    expect(find.text('Books'), findsOneWidget);
    expect(find.text('K 50,000'), findsOneWidget);
    expect(find.text('Snacks'), findsOneWidget);
    expect(find.text('K 80,000'), findsOneWidget);
    expect(textOf(tester, 'plan-planned-out'), 'K 200,000');
    final row = await foodRow(tester, store, next);
    expect(row.own, isTrue);
    expect(row.parts, [books, (name: 'Snacks', amount: 80000)]);
  });

  testWidgets('removing a middle part keeps the others', (tester) async {
    final store = await setup(tester);
    final next = nextOf(store);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await enter(tester, 'amount-field', '1000');
    await tester.pump();
    for (final (i, n, a) in [
      (0, 'A', '100'),
      (1, 'B', '200'),
      (2, 'C', '300'),
    ]) {
      await tapAndSettle(tester, find.byKey(const Key('add-part')));
      await enter(tester, 'part-name-$i', n);
      await enter(tester, 'part-amount-$i', a);
    }
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('remove-part-1')));
    await tester.pump();
    expect(fieldText(tester, 'part-name-0'), 'A');
    expect(fieldText(tester, 'part-name-1'), 'C');
    expect(find.text('Not split yet K 600'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect((await foodRow(tester, store, next)).parts, [
      (name: 'A', amount: 100),
      (name: 'C', amount: 300),
    ]);
  });

  testWidgets('over-split shows Over by', (tester) async {
    await setup(tester);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await enter(tester, 'amount-field', '100');
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await enter(tester, 'part-name-0', 'A');
    await enter(tester, 'part-amount-0', '80');
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await enter(tester, 'part-name-1', 'B');
    await enter(tester, 'part-amount-1', '50');
    await tester.pump();
    expect(find.text('Over by K 30'), findsOneWidget);
    await enter(tester, 'part-amount-1', '20');
    await tester.pump();
    expect(find.text('Fully split'), findsOneWidget);
  });

  testWidgets('dialog opens with the parts in effect', (tester) async {
    await setup(tester, parts: [books]);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    expect(fieldText(tester, 'part-name-0'), 'Books');
    expect(fieldText(tester, 'part-amount-0'), '50000');
  });

  testWidgets(
    'unchanged amount, changed parts under Only month saves a month row',
    (tester) async {
      final store = await setup(tester, parts: [books]);
      final next = nextOf(store);
      await openPlan(tester);
      await tapAndSettle(tester, find.text('Food'));
      await tapAndSettle(tester, find.byKey(const Key('only-month')));
      await enter(tester, 'part-amount-0', '60000');
      await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
      final row = await foodRow(tester, store, next);
      expect(row.own, isTrue);
      expect(row.parts, [(name: 'Books', amount: 60000)]);
      final cur = (await tester.runAsync(
        () => store.partsFor(foodOf(store).id, store.currentMonth),
      ))!;
      expect(cur, [books]);
    },
  );

  testWidgets('unchanged amount and parts saves nothing', (tester) async {
    final store = await setup(tester, parts: [books]);
    final next = nextOf(store);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect((await foodRow(tester, store, next)).own, isFalse);
  });

  testWidgets('blank part row is ignored', (tester) async {
    final store = await setup(tester);
    final next = nextOf(store);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await enter(tester, 'amount-field', '1000');
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsNothing);
    expect(find.text('Enter a name'), findsNothing);
    expect((await foodRow(tester, store, next)).parts, isEmpty);
  });

  testWidgets('bad part row shows an error', (tester) async {
    await setup(tester);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await enter(tester, 'amount-field', '1000');
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await enter(tester, 'part-name-0', 'Books');
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.text('Enter an amount'), findsOneWidget);
    expect(find.byType(LucentDialog), findsOneWidget);
  });

  testWidgets('empty amount hides split and drops it', (tester) async {
    final store = await setup(tester, parts: [books]);
    final next = nextOf(store);
    await openPlan(tester);
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.byKey(const Key('usual-from')));
    await enter(tester, 'amount-field', '');
    await tester.pump();
    expect(find.byKey(const Key('add-part')), findsNothing);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(
      (await tester.runAsync(() => store.partsFor(foodOf(store).id, next)))!,
      isEmpty,
    );
    expect((await foodRow(tester, store, next)).amount, isNull);
  });

  testWidgets('tree shows every part and the remainder', (tester) async {
    final store = await setup(tester);
    await tester.runAsync(
      () => store.setBase(
        foodOf(store).id,
        100,
        parts: [for (var i = 1; i <= 5; i++) (name: 'P$i', amount: i)],
      ),
    );
    await openPlan(tester);
    expect(find.byType(TreeList), findsOneWidget);
    for (var i = 1; i <= 5; i++) {
      expect(find.text('P$i'), findsOneWidget);
      expect(find.text('K $i'), findsOneWidget);
    }
    expect(find.text('not split yet'), findsOneWidget);
    expect(find.text('K 85'), findsOneWidget);
  });
}
