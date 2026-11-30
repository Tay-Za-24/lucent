import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/db.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A fresh database file per test (in-memory databases are shared in a process).
Future<AppStore> _open() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final dir = await Directory.systemTemp.createTemp('lucent_plan');
  addTearDown(() => dir.delete(recursive: true));
  return AppStore.open(path: '${dir.path}/lucent.db');
}

void main() {
  late AppStore store;
  late DateTime cur;
  DateTime m(int n) => DateTime(cur.year, cur.month + n);

  Future<String> expenseCat([String name = 'Food']) async =>
      (await store.addCategory(name, Kind.expense, 0)).id;
  Future<String> incomeCat([String name = 'Salary']) async =>
      (await store.addCategory(name, Kind.income, 0)).id;
  Future<PlanRowView> row(String id, int n) async {
    final plan = await store.monthPlan(m(n));
    final r = [...plan.expense, ...plan.income].firstWhere((x) => x.category.id == id);
    return PlanRowView(r.amount, r.own);
  }

  setUp(() async {
    store = await _open();
    cur = store.currentMonth;
  });

  test('upgrade v2 keeps every month\'s limit', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('lucent_v3');
    final p = '${dir.path}/lucent.db';
    final v2 = await openLucentDb(path: p, version: 2);
    await v2.insert('categories', {
      'id': 'c1',
      'name': 'Food',
      'kind': 'expense',
      'color': 0,
      'archived': 0,
      'created_at': 1,
    });
    for (final e in {-2: 1000, 0: 2000, 1: null, 3: 3000}.entries) {
      await v2.insert('budgets', {
        'id': 'b${e.key}',
        'category_id': 'c1',
        'month': monthKey(m(e.key)),
        'amount': e.value,
      });
    }
    await v2.close();

    final s = await AppStore.open(path: p);
    Future<int?> lim(int n) async => (await s.monthData(m(n))).limits['c1'];
    expect(await lim(-2), 1000);
    expect(await lim(-1), 1000);
    expect(await lim(0), 2000);
    expect(await lim(1), isNull);
    expect(await lim(2), isNull);
    expect(await lim(3), 3000);
    expect(await lim(5), 3000);
    final past = await s.pastMonths();
    expect(past.map((x) => x.month), [m(-2)]);
    final db = await openLucentDb(path: p);
    expect(await db.getVersion(), dbVersion);
    await db.close();
    await dir.delete(recursive: true);
  });

  test('own month amount beats base', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setMonthAmount(c1, m(1), 4000);
    final a = await row(c1, 1);
    expect((a.amount, a.own), (4000, true));
    final b = await row(c1, 2);
    expect((b.amount, b.own), (5000, false));
  });

  test('none this month hides base', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setMonthAmount(c1, m(1), null);
    final a = await row(c1, 1);
    expect((a.amount, a.own), (null, true));
    expect((await row(c1, 2)).amount, 5000);
  });

  test('reset returns to base', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setMonthAmount(c1, m(1), null);
    await store.clearMonthAmount(c1, m(1));
    final a = await row(c1, 1);
    expect((a.amount, a.own), (5000, false));
  });

  test('base change keeps other months\' own amounts', () async {
    final c1 = await expenseCat();
    await store.setMonthAmount(c1, m(2), 4000);
    await store.setBase(c1, 6000);
    expect((await row(c1, 0)).amount, 6000);
    expect((await row(c1, 1)).amount, 6000);
    expect((await row(c1, 2)).amount, 4000);
  });

  test('base from a later month, then latest edit wins', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setBase(c1, 7000, from: m(4));
    expect((await row(c1, 3)).amount, 5000);
    expect((await row(c1, 4)).amount, 7000);
    final later = await store.laterBaseChanges(c1, m(0));
    expect(later.map((x) => (x.month, x.amount)), [(m(4), 7000)]);
    await store.setBase(c1, 4800);
    expect((await row(c1, 4)).amount, 4800);
    expect(await store.laterBaseChanges(c1, m(0)), isEmpty);
  });

  test('every later usual change is listed, and replaced together', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setBase(c1, 7000, from: m(4));
    await store.setBase(c1, 8000, from: m(7));
    final later = await store.laterBaseChanges(c1, m(0));
    expect(later.map((x) => (x.month, x.amount)), [(m(4), 7000), (m(7), 8000)]);
    await store.setBase(c1, 4800);
    expect(await store.laterBaseChanges(c1, m(0)), isEmpty);
    expect((await row(c1, 7)).amount, 4800);
  });

  test('clearing the usual amount', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 5000);
    await store.setBase(c1, null);
    expect(store.limits.containsKey(c1), isFalse);
    expect(store.bases[c1], isNull);
    expect((await row(c1, 3)).amount, isNull);
  });

  test('base change clears own amount at its month', () async {
    final c1 = await expenseCat();
    await store.setMonthAmount(c1, m(0), 100);
    await store.setBase(c1, 200);
    expect(store.limits[c1], 200);
  });

  test('past months keep their limits', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 1000, from: m(-1));
    await store.setBase(c1, 9000);
    expect((await store.monthData(m(-1))).limits[c1], 1000);
    expect(await store.baseAmount(c1, m(-1)), 1000);
    expect(store.bases[c1], 9000);
  });

  test('income plan and expectedIn', () async {
    await expenseCat();
    final c2 = await incomeCat();
    expect(store.expectedIn, isNull);
    await store.setBase(c2, 120000);
    expect(store.expectedIn, 120000);
    expect((await store.monthPlan(m(1))).income.single.amount, 120000);
    expect(store.budgetLines().any((l) => l.category.id == c2), isFalse);
  });

  test('MonthPlan totals', () async {
    final a = await expenseCat('Rent');
    final b = await expenseCat('Food');
    final inc = await incomeCat();
    await store.setBase(a, 45000);
    await store.setBase(b, 20000);
    await store.setBase(inc, 120000);
    await store.setGoal(const SavingsGoal(GoalKind.amount, 20000));
    final plan = await store.monthPlan(m(0));
    expect(plan.expectedIn, 120000);
    expect(plan.plannedOut, 65000);
    expect(plan.leftToSave, 55000);
    expect(plan.goalProgress!.reached, isTrue);
  });

  test('MonthPlan percent goal without income', () async {
    await expenseCat();
    await store.setGoal(const SavingsGoal(GoalKind.percent, 20));
    final gp = (await store.monthPlan(m(0))).goalProgress!;
    expect(gp.needsIncome, isTrue);
    expect(gp.reached, isFalse);
  });

  test('archived categories', () async {
    final c1 = await expenseCat();
    await store.setBase(c1, 500);
    final c = store.categoryById(c1)!..archived = true;
    await store.updateCategory(c);
    expect((await store.monthPlan(m(1))).expense, isEmpty);
    await store.setMonthAmount(c1, m(1), 10);
    final plan = await store.monthPlan(m(1));
    expect(plan.expense.single.category.id, c1);
    expect(plan.plannedOut, 10);
  });

  test('decimals change converts planned amounts', () async {
    final c1 = await expenseCat();
    final c2 = await incomeCat();
    await store.setBase(c1, 5000);
    await store.setMonthAmount(c1, m(1), 4000);
    await store.setBase(c2, 100);
    await store.setDecimals(2);
    expect((await row(c1, 0)).amount, 500000);
    expect((await row(c1, 1)).amount, 400000);
    expect((await row(c2, 0)).amount, 10000);
  });

  test('pastMonths ignores income-only rows', () async {
    final c2 = await incomeCat();
    await store.setBase(c2, 100, from: m(-3));
    expect(await store.pastMonths(), isEmpty);
  });
}

class PlanRowView {
  PlanRowView(this.amount, this.own);
  final int? amount;
  final bool own;
}
