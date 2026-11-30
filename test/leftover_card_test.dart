import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/savings.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/screens/savings.dart';
import 'package:lucent/widgets/controls.dart';

import 'helpers.dart';

final oct = DateTime(2026, 10);

/// Onboards on [now] with Oct salary 100,000 and Oct food [food].
Future<AppStore> _start(WidgetTester tester, DateTime now, {int food = 50000}) async {
  final store = await openApp(tester, now: now);
  await onboard(tester);
  final foodId = store.categories.firstWhere((c) => c.name == 'Food').id;
  final salaryId = store.categories.firstWhere((c) => c.name == 'Salary').id;
  await tester.runAsync(() async {
    await store.saveEntry(
        kind: Kind.income, amount: 100000, categoryId: salaryId, date: DateTime(2026, 10, 1));
    await store.saveEntry(
        kind: Kind.expense, amount: food, categoryId: foodId, date: DateTime(2026, 10, 2));
  });
  await tester.pumpAndSettle();
  return store;
}

Future<void> _moveTo(WidgetTester tester, AppStore store, DateTime d) async {
  store.clock = () => d;
  await tester.runAsync(store.refreshMonth);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tapAndSettle(tester, f);
}

Finder _inCard(String text) =>
    find.descendant(of: find.byKey(const Key('leftover-card')), matching: find.text(text));

Future<void> _openPlan(WidgetTester tester) async {
  await tapAndSettle(tester, nav('Budgets'));
  await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
}

Finder _planLine(String text) =>
    find.descendant(of: find.byKey(const Key('plan-carried-in')), matching: find.text(text));

void main() {
  testWidgets('card appears in the last week', (tester) async {
    await _start(tester, DateTime(2026, 10, 27));
    expect(find.byKey(const Key('leftover-card')), findsOneWidget);
    expect(_inCard('October: K 50,000 left, 4 days to go'), findsOneWidget);
    expect(find.byKey(const Key('leftover-carry')), findsOneWidget);
    expect(find.byKey(const Key('leftover-save')), findsOneWidget);
    expect(find.byKey(const Key('leftover-discard')), findsOneWidget);
  });

  testWidgets('no card before the last week', (tester) async {
    await _start(tester, DateTime(2026, 10, 24));
    expect(find.byKey(const Key('leftover-card')), findsNothing);
  });

  testWidgets('no card when nothing is left', (tester) async {
    await _start(tester, DateTime(2026, 10, 27), food: 100000);
    expect(find.byKey(const Key('leftover-card')), findsNothing);
  });

  testWidgets('lock carry over', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    final log = captureHaptics(tester);
    await _tap(tester, find.byKey(const Key('leftover-carry')));
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.carry);
    expect(log, contains('HapticFeedbackType.mediumImpact'));
    expect(_inCard('Carrying over about K 50,000 to November'), findsOneWidget);
    expect(find.byKey(const Key('leftover-change')), findsOneWidget);
    expect(find.byKey(const Key('leftover-carry')), findsNothing);

    await _openPlan(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(_planLine('Carried over from October'), findsOneWidget);
    expect(_planLine('about K 50,000'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('plan-expected-in')), matching: find.text('K 50,000')),
      findsOneWidget,
    );
  });

  testWidgets('lock save picks a part', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await tester.runAsync(() async {
      await store.addSavings(amount: 1000, date: DateTime(2026, 10, 3));
      await store.saveSplit([(id: null, name: 'Travel', amount: 1000)]);
    });
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('leftover-save')));
    expect(find.byType(LucentDialog), findsOneWidget);
    await tapAndSettle(tester,
        find.descendant(of: find.byType(LucentDialog), matching: find.text('Travel')));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsNothing);
    final travel = store.savingsParts.single.id;
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.save);
    expect(store.choiceFor(oct)!.partId, travel);
    expect(_inCard('Putting about K 50,000 into Travel'), findsOneWidget);
  });

  testWidgets('change a locked choice', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await _tap(tester, find.byKey(const Key('leftover-carry')));
    await _tap(tester, find.byKey(const Key('leftover-change')));
    await _tap(tester, find.byKey(const Key('leftover-discard')));
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.discard);
    expect(_inCard('Discarding October’s leftover'), findsOneWidget);
  });

  testWidgets('after the month ends', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await _tap(tester, find.byKey(const Key('leftover-carry')));
    await _moveTo(tester, store, DateTime(2026, 11, 2));
    expect(_inCard('October: K 50,000 carried over to November'), findsOneWidget);
    expect(find.byKey(const Key('leftover-change')), findsOneWidget);

    await tapAndSettle(tester, nav('Entries'));
    final row = find.byKey(const Key('extra-carried'));
    expect(row, findsOneWidget);
    expect(find.text('SUN, 1 NOV'), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('Carried over from October')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('+K 50,000')), findsOneWidget);
    await tapAndSettle(tester, row);
    expect(find.byType(SavingsScreen), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Back'));

    await _openPlan(tester);
    await tapAndSettle(tester, find.byTooltip('Previous month'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(_planLine('K 50,000'), findsOneWidget);
    expect(find.textContaining('about'), findsNothing);
  });

  testWidgets('from savings row in Entries', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 20));
    await tester.runAsync(() async {
      await store.addSavings(amount: 5000, date: DateTime(2026, 10, 3));
      await store.takeSavings(amount: 1000, date: DateTime(2026, 10, 20), note: 'Shoes');
    });
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Entries'));
    final row = find.byKey(const Key('extra-from-savings'));
    expect(row, findsOneWidget);
    expect(find.text('TUE, 20 OCT'), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('From savings')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('Shoes')), findsOneWidget);
    expect(find.text('+K 1,000'), findsNWidgets(2), reason: 'row and day total');
  });

  testWidgets('history month detail includes extras', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await _tap(tester, find.byKey(const Key('leftover-carry')));
    await _moveTo(tester, store, DateTime(2026, 12, 2));
    await tapAndSettle(tester, nav('History'));
    await tapAndSettle(tester, find.text('November 2026'));
    expect(find.text('+K 50,000'), findsNWidgets(3), reason: 'In, row, day total');
    final row = find.byKey(const Key('extra-carried'));
    await tester.ensureVisible(row);
    expect(find.descendant(of: row, matching: find.text('Carried over from October')), findsOneWidget);
    await tapAndSettle(tester, row);
    expect(find.byType(SavingsScreen), findsNothing, reason: 'History is read-only');
  });

  testWidgets('card and extras masked when hidden', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await _tap(tester, find.byKey(const Key('leftover-carry')));
    await tester.runAsync(() => store.setHideAmounts(true));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leftover-card')), findsOneWidget);
    expect(find.textContaining('50,000'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Carrying over about K Amount hidden')), findsOneWidget);
    await _openPlan(tester);
    expect(find.byKey(const Key('plan-carried-in')), findsOneWidget);
    expect(find.textContaining('50,000'), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Back'));
    await _moveTo(tester, store, DateTime(2026, 11, 2));
    expect(find.textContaining('50,000'), findsNothing);
    await tapAndSettle(tester, nav('Entries'));
    expect(find.byKey(const Key('extra-carried')), findsOneWidget);
    expect(find.textContaining('50,000'), findsNothing);
  });

  testWidgets('changing a settled save warns when a part goes below zero', (tester) async {
    final store = await _start(tester, DateTime(2026, 10, 27));
    await tester.runAsync(() async {
      await store.addSavings(amount: 1000, date: DateTime(2026, 10, 3));
      await store.saveSplit([(id: null, name: 'Travel', amount: 1000)]);
    });
    final travel = store.savingsParts.single.id;
    await tester.runAsync(() => store.chooseLeftover(oct, LeftoverChoice.save, partId: travel));
    await _moveTo(tester, store, DateTime(2026, 11, 2));
    expect(store.savingsBalances[travel], 51000);
    await tester.runAsync(
        () => store.takeSavings(amount: 51000, partId: travel, date: DateTime(2026, 11, 2)));
    await tester.pumpAndSettle();
    expect(_inCard('October: K 50,000 saved to Travel'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('leftover-change')));
    await _tap(tester, find.byKey(const Key('leftover-discard')));
    expect(find.text('Travel will be K 50,000 below zero.'), findsOneWidget);
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.save, reason: 'not changed yet');
    await tapAndSettle(tester, find.byKey(const Key('confirm-below-zero')));
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.discard);
    expect(store.savingsBalances[travel], -50000);
  });
}
