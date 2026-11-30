import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/db.dart';
import 'package:lucent/data/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

final _today = DateTime(2026, 10, 20);

/// A fresh database file per test (in-memory databases are shared in a process).
Future<AppStore> _open() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final dir = await Directory.systemTemp.createTemp('lucent_savings');
  addTearDown(() => dir.delete(recursive: true));
  return AppStore.open(path: '${dir.path}/lucent.db', clock: () => _today);
}

void main() {
  late AppStore store;

  Future<void> seed() async {
    await store.addSavings(amount: 500000, date: _today, note: 'Starting amount');
    await store.addSavings(amount: 20000, date: _today);
  }

  setUp(() async => store = await _open());

  test('starting amount and add money build the balance', () async {
    await seed();
    expect(store.savingsTotal, 520000);
    expect(store.savingsBalances[null], 520000);
    expect(store.hasSavings, isTrue);
  });

  test('add money does not touch the month', () async {
    await seed();
    expect(store.totalIn, 0);
    expect(store.totalOut, 0);
    expect(store.net, 0);
  });

  test('take out over balance throws', () async {
    await store.addSavings(amount: 1000, date: _today);
    await expectLater(store.takeSavings(amount: 1001, date: _today), throwsArgumentError);
    expect(store.savingsBalances[null], 1000);
    await store.takeSavings(amount: 400, date: _today);
    expect(store.savingsTotal, 600);
  });

  test('split moves money into parts and back', () async {
    await seed();
    await store.saveSplit([
      (id: null, name: 'Travel', amount: 300000),
      (id: null, name: 'Emergency', amount: 100000),
    ]);
    final travel = store.savingsParts.firstWhere((p) => p.name == 'Travel');
    final emergency = store.savingsParts.firstWhere((p) => p.name == 'Emergency');
    expect(store.savingsParts.map((p) => p.name), ['Travel', 'Emergency']);
    expect(store.savingsBalances[travel.id], 300000);
    expect(store.savingsBalances[emergency.id], 100000);
    expect(store.savingsBalances[null], 120000);

    await store.saveSplit([(id: travel.id, name: 'Trips', amount: 250000)]);
    expect(store.savingsParts.map((p) => p.name), ['Trips']);
    expect(store.savingsBalances[travel.id], 250000);
    expect(store.savingsBalances[emergency.id], isNull);
    expect(store.savingsBalances[null], 270000);
    expect(store.savingsTotal, 520000);
  });

  test('split over total throws', () async {
    await seed();
    await expectLater(
      store.saveSplit([(id: null, name: 'Travel', amount: 520001)]),
      throwsArgumentError,
    );
    expect(store.savingsParts, isEmpty);
    expect(store.savingsBalances[null], 520000);
    await expectLater(
      store.saveSplit([(id: null, name: '  ', amount: 1)]),
      throwsArgumentError,
    );
    expect(store.savingsParts, isEmpty);
  });

  test('split keeps a part that is below zero as it is', () async {
    await seed();
    await store.saveSplit([(id: null, name: 'Travel', amount: 100000)]);
    final travel = store.savingsParts.single;
    await store.takeSavings(amount: 100000, partId: travel.id, date: _today);
    final first = store.savingsMoves.firstWhere((m) => m.kind.name == 'move');
    await store.deleteSavingsMove(first.id);
    expect(store.savingsBalances[travel.id], -100000);
    await store.saveSplit([(id: travel.id, name: 'Trips', amount: -100000)]);
    expect(store.savingsBalances[travel.id], -100000);
    expect(store.savingsParts.single.name, 'Trips');
    await expectLater(
      store.saveSplit([(id: travel.id, name: 'Trips', amount: -1)]),
      throwsArgumentError,
    );
  });

  test('delete a move', () async {
    await seed();
    final add = store.savingsMoves.firstWhere((m) => m.amount == 20000);
    await store.deleteSavingsMove(add.id);
    expect(store.savingsTotal, 500000);
    expect(store.savingsMoves.length, 1);
  });

  test('decimals convert savings', () async {
    await seed();
    await store.setDecimals(2);
    expect(store.savingsTotal, 52000000);
    expect(store.savingsMoves.map((m) => m.amount), contains(50000000));
  });

  test('v4 database upgrades to v5', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('lucent_v5');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/lucent.db';
    final v4 = await openLucentDb(path: path, version: 4);
    await v4.insert('categories', {
      'id': 'c1',
      'name': 'Food',
      'kind': 'expense',
      'color': 0,
      'archived': 0,
      'created_at': 1,
    });
    await v4.insert('budgets', {
      'id': 'b1',
      'category_id': 'c1',
      'month': '2026-10',
      'amount': 1000,
      'scope': 'base',
    });
    await v4.close();
    final v5 = await openLucentDb(path: path, version: 5);
    expect((await v5.query('categories')).length, 1);
    expect((await v5.query('budgets')).length, 1);
    final names = (await v5.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'"))
        .map((r) => r['name'])
        .toSet();
    expect(names, containsAll(['savings_moves', 'savings_parts', 'month_choices']));
    await v5.close();
  });

  testWidgets('entry form defaults to the clock date', (tester) async {
    await openApp(tester, now: DateTime(2026, 10, 20));
    await onboard(tester);
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    expect(find.text('Tue, 20 Oct 2026'), findsOneWidget);
  });
}
