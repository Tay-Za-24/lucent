import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/db.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/plan.dart';
import 'package:lucent/data/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const books = (name: 'Books', amount: 50000);
const snacks = (name: 'Snacks', amount: 80000);

void main() {
  late AppStore store;
  late DateTime cur;
  late String path;
  DateTime m(int n) => DateTime(cur.year, cur.month + n);

  Future<String> expenseCat([String name = 'Food']) async =>
      (await store.addCategory(name, Kind.expense, 0)).id;
  Future<PlanRow> row(String id, int n) async {
    final plan = await store.monthPlan(m(n));
    return [...plan.expense, ...plan.income].firstWhere((x) => x.category.id == id);
  }

  Future<Object?> raw(String sql) async {
    final db = await openLucentDb(path: path);
    // Same file, same shared connection: do not close it.
    return (await db.rawQuery(sql)).first.values.first;
  }

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('lucent_parts');
    addTearDown(() => dir.delete(recursive: true));
    path = '${dir.path}/lucent.db';
    store = await AppStore.open(path: path);
    cur = store.currentMonth;
  });

  test('upgrade v3 keeps amounts and adds an empty parts table', () async {
    final dir = await Directory.systemTemp.createTemp('lucent_v4');
    addTearDown(() => dir.delete(recursive: true));
    final p = '${dir.path}/lucent.db';
    final v3 = await openLucentDb(path: p, version: 3);
    await v3.insert('categories', {
      'id': 'c1',
      'name': 'Food',
      'kind': 'expense',
      'color': 0,
      'archived': 0,
      'created_at': 1,
    });
    for (final e in [(-1, 1000, 'base'), (2, 3000, 'base'), (1, 500, 'month')]) {
      await v3.insert('budgets', {
        'id': 'b${e.$1}',
        'category_id': 'c1',
        'month': monthKey(m(e.$1)),
        'amount': e.$2,
        'scope': e.$3,
      });
    }
    await v3.close();

    final s = await AppStore.open(path: p);
    Future<int?> lim(int n) async => (await s.monthData(m(n))).limits['c1'];
    expect([for (final n in [-1, 0, 1, 2, 4]) await lim(n)], [1000, 1000, 500, 3000, 3000]);
    final db = await openLucentDb(path: p);
    expect(await db.getVersion(), dbVersion);
    expect((await db.rawQuery('SELECT COUNT(*) AS n FROM budget_parts')).first['n'], 0);
    expect(
      await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND name='idx_budget_parts_budget'"),
      isNotEmpty,
    );
    await db.close();
  });

  test('usual parts show in later months', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, parts: [books, snacks]);
    expect((await row(c, 3)).parts, [books, snacks]);
    expect(await store.partsFor(c, m(3)), [books, snacks]);
  });

  test('month parts beat usual, use usual brings them back', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, parts: [books, snacks]);
    await store.setMonthAmount(c, m(1), 150000, parts: [snacks]);
    expect((await row(c, 1)).parts, [snacks]);
    expect((await row(c, 2)).parts, [books, snacks]);
    await store.clearMonthAmount(c, m(1));
    expect((await row(c, 1)).parts, [books, snacks]);
  });

  test('setBase parts null keeps the split, empty list clears it', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, parts: [books]);
    await store.setBase(c, 250000);
    expect((await row(c, 0)).parts, [books]);
    expect((await row(c, 0)).amount, 250000);
    await store.setBase(c, 250000, parts: []);
    expect((await row(c, 0)).parts, isEmpty);
  });

  test('setMonthAmount parts null copies the split in effect', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, parts: [books]);
    await store.setMonthAmount(c, m(1), 9000);
    final r = await row(c, 1);
    expect(r.parts, [books]);
    expect(r.own, isTrue);
  });

  test('no amount stores no parts', () async {
    final c = await expenseCat();
    await store.setBase(c, null, parts: [books]);
    expect(await store.partsFor(c, m(0)), isEmpty);
    expect(await raw('SELECT COUNT(*) FROM budget_parts'), 0);
  });

  test('later base rows take their parts with them', () async {
    final c = await expenseCat();
    await store.setBase(c, 1000, parts: [books]);
    await store.setBase(c, 2000, from: m(3), parts: [snacks]);
    await store.setMonthAmount(c, m(0), 500, parts: [snacks]);
    await store.setBase(c, 900, parts: [books]);
    expect(
      await raw(
        'SELECT COUNT(*) FROM budget_parts p LEFT JOIN budgets b ON b.id = p.budget_id '
        'WHERE b.id IS NULL',
      ),
      0,
    );
    expect(await raw('SELECT COUNT(*) FROM budget_parts'), 1);
    expect((await row(c, 5)).parts, [books]);
  });

  test('deleting an unused category with a split works', () async {
    final c = await store.addCategory('Food', Kind.expense, 0);
    await store.setBase(c.id, 1000, parts: [books]);
    expect(await store.deleteCategory(c), isTrue);
    expect(await raw('SELECT COUNT(*) FROM budget_parts'), 0);
  });

  test('parts keep their order and survive an amount change', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, from: m(0), parts: [snacks, books]);
    await store.setBase(c, 300000, from: m(0));
    expect((await row(c, 0)).parts, [snacks, books]);
  });

  test('invalid parts are rejected', () async {
    final c = await expenseCat();
    await store.setBase(c, 777);
    for (final bad in [
      (name: '  ', amount: 5),
      (name: 'x' * 41, amount: 5),
      (name: 'Ok', amount: 0),
    ]) {
      await expectLater(store.setBase(c, 100, parts: [bad]), throwsArgumentError);
      await expectLater(store.setMonthAmount(c, m(1), 100, parts: [bad]), throwsArgumentError);
    }
    expect(await store.partsFor(c, m(0)), isEmpty);
    expect((await row(c, 0)).amount, 777);
    await store.setBase(c, 100, parts: [(name: ' Books ', amount: 1)]);
    expect((await row(c, 0)).parts.single.name, 'Books');
  });

  test('decimals change converts part amounts', () async {
    final c = await expenseCat();
    await store.setBase(c, 90000, parts: [(name: 'A', amount: 50000), (name: 'B', amount: 40)]);
    await store.setDecimals(2);
    expect([for (final p in await store.partsFor(c, m(0))) p.amount], [5000000, 4000]);
    await store.setDecimals(0);
    expect([for (final p in await store.partsFor(c, m(0))) p.amount], [50000, 40]);
    await store.setDecimals(2);
    await store.setBase(c, 90000, parts: [(name: 'C', amount: 40)]);
    await store.setDecimals(0);
    expect((await store.partsFor(c, m(0))).single.amount, 1);
  });

  test('setBase parts null keeps the usual split, not a month-only one', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, from: m(-1), parts: [books, snacks]);
    await store.setMonthAmount(c, m(0), 150000, parts: [(name: 'Party', amount: 150000)]);
    await store.setBase(c, 250000);
    expect(await store.partsFor(c, m(1)), [books, snacks]);
    expect(await store.partsFor(c, m(0)), [books, snacks]);
    expect((await store.monthData(m(1))).limits[c], 250000);
  });

  test('month row with no amount hides the usual parts', () async {
    final c = await expenseCat();
    await store.setBase(c, 200000, parts: [books]);
    await store.setMonthAmount(c, m(1), null);
    expect(await store.partsFor(c, m(1)), isEmpty);
    expect(await store.partsFor(c, m(2)), [books]);
  });

  test('partNameError', () {
    expect(partNameError(''), 'Enter a name');
    expect(partNameError('x' * 41), 'Up to 40 characters');
    expect(partNameError(' Books '), isNull);
    expect(partNameError('${'x' * 39}\u{1F44D}'), isNull);
  });

  test('BudgetPart lists compare by value', () {
    expect(listEquals([books], [(name: 'Books', amount: 50000)]), isTrue);
  });
}
