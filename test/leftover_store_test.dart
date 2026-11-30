import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/savings.dart';
import 'package:lucent/data/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final oct = DateTime(2026, 10);
final nov = DateTime(2026, 11);

void main() {
  late AppStore store;
  late DateTime now;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('lucent_leftover');
    addTearDown(() => dir.delete(recursive: true));
    now = DateTime(2026, 10, 27);
    store = await AppStore.open(path: '${dir.path}/lucent.db', clock: () => now);
    final salary = await store.addCategory('Salary', Kind.income, 0);
    final food = await store.addCategory('Food', Kind.expense, 1);
    await store.saveEntry(
        kind: Kind.income, amount: 100000, categoryId: salary.id, date: DateTime(2026, 10, 1));
    await store.saveEntry(
        kind: Kind.expense, amount: 60000, categoryId: food.id, date: DateTime(2026, 10, 5));
  });

  Future<void> moveTo(DateTime d) async {
    now = d;
    await store.refreshMonth();
  }

  test('carry shows as money in next month', () async {
    await store.setGoal(const SavingsGoal(GoalKind.amount, 30000));
    expect(store.leftoverCard!.amount, 40000);
    await store.chooseLeftover(oct, LeftoverChoice.carry);
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.carry);
    expect(store.leftoverCard!.choice!.choice, LeftoverChoice.carry);

    final early = await store.monthPlan(nov);
    expect(early.carriedIn, 40000);
    expect(early.carriedFrom, oct);
    expect(early.carriedFinal, isFalse);
    expect(early.expectedIn, 40000);

    await moveTo(DateTime(2026, 11, 2));
    expect(store.totalIn, 40000);
    expect(store.current.entryIncome, 0);
    expect(store.current.carried, 40000);
    expect(store.monthExtras.single.kind, ExtraKind.carried);
    final plan = await store.monthPlan(nov);
    expect(plan.carriedIn, 40000);
    expect(plan.carriedFinal, isTrue);
    expect(store.expectedIn, 40000);

    final octData = await store.monthData(oct);
    expect(octData.totalIn, 100000);
    expect(octData.goalProgress!.saved, 40000);
    expect(octData.goalProgress!.reached, isTrue);
  });

  test('goal ignores carried money', () async {
    await store.setGoal(const SavingsGoal(GoalKind.amount, 30000));
    await store.chooseLeftover(oct, LeftoverChoice.carry);
    await moveTo(DateTime(2026, 11, 2));
    expect(store.net, 40000);
    expect(store.goalProgress!.saved, 0);
    expect(store.goalProgress!.reached, isFalse);
  });

  test('choice cannot change after the window', () async {
    await store.chooseLeftover(oct, LeftoverChoice.carry);
    await moveTo(DateTime(2026, 11, 8));
    await expectLater(store.chooseLeftover(oct, LeftoverChoice.save), throwsArgumentError);
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.carry);
  });

  test('changing a choice replaces it', () async {
    await store.chooseLeftover(oct, LeftoverChoice.carry);
    await store.chooseLeftover(oct, LeftoverChoice.discard);
    expect(store.choiceFor(oct)!.choice, LeftoverChoice.discard);
    await moveTo(DateTime(2026, 11, 2));
    expect(store.totalIn, 0);
  });

  test('save adds the settled leftover to savings', () async {
    await store.chooseLeftover(oct, LeftoverChoice.save);
    expect(store.savingsTotal, 0);
    await moveTo(DateTime(2026, 11, 1));
    expect(store.savingsTotal, 40000);
    expect(store.hasSavings, isTrue);
    expect(store.totalIn, 0);
  });

  test('take out counts as money in this month', () async {
    await store.addSavings(amount: 5000, date: DateTime(2026, 10, 2));
    await store.takeSavings(amount: 2000, date: DateTime(2026, 10, 20), note: 'Trip');
    expect(store.totalIn, 102000);
    expect(store.current.entryIncome, 100000);
    expect(store.monthExtras.single.kind, ExtraKind.fromSavings);
    expect(store.leftoverCard!.amount, 42000);
  });

  test('past months include extras', () async {
    await store.chooseLeftover(oct, LeftoverChoice.carry);
    await moveTo(DateTime(2026, 12, 2));
    final past = await store.pastMonths();
    final n = past.firstWhere((m) => m.month == nov);
    expect(n.totalIn, 40000);
    expect(n.totalOut, 0);
    final o = past.firstWhere((m) => m.month == oct);
    expect(o.totalIn, 100000);
  });
}
