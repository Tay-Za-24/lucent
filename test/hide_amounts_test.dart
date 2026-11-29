import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/widgets/budget_ring.dart';
import 'package:lucent/widgets/common.dart';
import 'package:lucent/widgets/pixel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

Future<String> _path() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final dir = await Directory.systemTemp.createTemp('lucent_hide');
  addTearDown(() => dir.delete(recursive: true));
  return '${dir.path}/lucent.db';
}

void main() {
  test('mask text', () async {
    final s = await AppStore.open(path: await _path());
    await s.setHideAmounts(true);
    expect(shownMoney(s, -5000), 'K •••••');
    expect(shownMoney(s, 5000, plus: true), 'K •••••');
    expect(shownPercent(s, 37), '••%');
    await s.setCurrency('');
    expect(shownMoney(s, 1), '•••••');
    await s.setHideAmounts(false);
    await s.setCurrency('K');
    expect(shownMoney(s, 5000), 'K 5,000');
  });

  test('remembered after reopening', () async {
    final path = await _path();
    var s = await AppStore.open(path: path);
    await s.setHideAmounts(true);
    s = await AppStore.open(path: path);
    expect(s.hideAmounts, true);
    await s.setHideAmounts(false);
    s = await AppStore.open(path: path);
    expect(s.hideAmounts, false);
  });

  testWidgets('eye on Home hides every amount', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food').id;
    final salary = store.categories.firstWhere((c) => c.name == 'Salary').id;
    final cur = store.currentMonth;
    final today = DateTime.now();
    await tester.runAsync(() async {
      await store.saveEntry(kind: Kind.expense, amount: 12345, categoryId: food, date: today);
      await store.saveEntry(kind: Kind.income, amount: 987654, categoryId: salary, date: today);
      await store.setBase(food, 50000, parts: [(name: 'Books', amount: 20000)]);
      await store.setBase(food, 30000, from: DateTime(cur.year, cur.month + 1));
      await store.setGoal(const SavingsGoal(GoalKind.percent, 37));
    });
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.byKey(const Key('toggle-amounts')));
    expect(find.byType(PixelMask), findsWidgets);
    expect(find.byTooltip('Show amounts'), findsOneWidget);

    void gone() {
      for (final s in ['12,345', '987,654', '975,309', '50,000', '20,000', '30,000', '37%']) {
        expect(find.textContaining(s, findRichText: true), findsNothing, reason: s);
      }
    }

    gone();
    expect(find.byType(DitherBar), findsWidgets);
    await tapAndSettle(tester, nav('Entries'));
    gone();
    await tapAndSettle(tester, nav('Budgets'));
    gone();
    await tester.runAsync(() => store.setBudgetDisplay(BudgetDisplay.ring));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetRing), findsOneWidget);
    gone();
    expect(find.byType(PixelMask), findsWidgets);
    expect(find.text('100%'), findsNothing);
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    gone();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Settings'));
    gone();
    await tapAndSettle(tester, nav('Home'));
    await tapAndSettle(tester, find.byKey(const Key('toggle-amounts')));
    expect(find.textContaining('975,309', findRichText: true), findsWidgets);
  });

  testWidgets('typing still shows digits while hidden', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() => store.setHideAmounts(true));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    await tester.enterText(find.byType(TextField).first, '4321');
    expect(find.text('4321'), findsOneWidget);
  });
}
