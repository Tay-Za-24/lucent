import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/screens/savings.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:lucent/widgets/pixel.dart';

import 'helpers.dart';

final _now = DateTime(2026, 10, 20);

Future<AppStore> _start(WidgetTester tester) async {
  final store = await openApp(tester, now: _now);
  await onboard(tester);
  return store;
}

/// Home with savings: 500,000 starting amount, optionally Travel 300,000.
Future<AppStore> _withSavings(WidgetTester tester, {bool travel = false}) async {
  final store = await _start(tester);
  await tester.runAsync(() async {
    await store.addSavings(amount: 500000, date: _now, note: 'Starting amount');
    if (travel) await store.saveSplit([(id: null, name: 'Travel', amount: 300000)]);
  });
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tapAndSettle(tester, f);
}

Future<void> _openSavings(WidgetTester tester) => _tap(tester, find.byKey(const Key('savings-section')));

String _remainder(WidgetTester tester) => tester
    .widget<Text>(find.descendant(
      of: find.byKey(const Key('split-remainder')),
      matching: find.byType(Text),
    ))
    .data!;

String? _travel(AppStore s) => s.savingsParts.firstWhere((p) => p.name == 'Travel').id;

void main() {
  testWidgets('starting amount from Home', (tester) async {
    final store = await _start(tester);
    expect(find.text('How much have you saved so far?'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('set-starting-amount')));
    expect(find.byType(LucentDialog), findsOneWidget);
    expect(find.text('Starting amount'), findsOneWidget, reason: 'note is prefilled');
    await tester.enterText(find.byKey(const Key('amount-field')), '500000');
    await tester.pump();
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsNothing);
    expect(log, contains('HapticFeedbackType.mediumImpact'));
    expect(store.savingsTotal, 500000);
    expect(store.savingsMoves.single.note, 'Starting amount');
    expect(store.totalIn, 0);
    final total = find.byKey(const Key('savings-total'));
    await tester.ensureVisible(total);
    expect(find.descendant(of: total, matching: find.text('K 500,000')), findsOneWidget);
    expect(find.text('How much have you saved so far?'), findsNothing);
  });

  testWidgets('split into parts like a category', (tester) async {
    final store = await _withSavings(tester);
    await _openSavings(tester);
    expect(find.byType(SavingsScreen), findsOneWidget);
    await _tap(tester, find.byKey(const Key('split-savings')));
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tester.enterText(find.byKey(const Key('part-name-0')), 'Travel');
    await tester.enterText(find.byKey(const Key('part-amount-0')), '300000');
    await tester.pump();
    expect(_remainder(tester), 'Not split yet K 200,000');
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsNothing);
    expect(store.savingsBalances[_travel(store)], 300000);
    expect(store.savingsBalances[null], 200000);

    await tapAndSettle(tester, find.byTooltip('Back'));
    final section = find.byKey(const Key('savings-section'));
    await tester.ensureVisible(section);
    expect(find.descendant(of: section, matching: find.text('Travel')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('K 300,000')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('not split yet')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('K 200,000')), findsOneWidget);
  });

  testWidgets('split over total is blocked', (tester) async {
    final store = await _withSavings(tester);
    await _openSavings(tester);
    await _tap(tester, find.byKey(const Key('split-savings')));
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tester.enterText(find.byKey(const Key('part-name-0')), 'Travel');
    await tester.enterText(find.byKey(const Key('part-amount-0')), '600000');
    await tester.pump();
    expect(_remainder(tester), 'Over by K 100,000');
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsOneWidget);
    expect(log, contains('HapticFeedbackType.heavyImpact'));
    expect(store.savingsParts, isEmpty);
    expect(store.savingsBalances[null], 500000);
  });

  testWidgets('take out is money in this month', (tester) async {
    final store = await _withSavings(tester, travel: true);
    await _openSavings(tester);
    await _tap(tester, find.byKey(const Key('take-out')));
    expect(find.text('Take out'), findsWidgets);
    await tester.enterText(find.byKey(const Key('amount-field')), '100000');
    await tapAndSettle(tester, find.descendant(
        of: find.byKey(const Key('savings-part-picker')), matching: find.text('Travel')));
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsNothing);
    expect(store.savingsBalances[_travel(store)], 200000);
    expect(find.text('K 200,000'), findsWidgets);
    await tapAndSettle(tester, find.byTooltip('Back'));
    expect(store.totalIn, 100000);
    expect(find.text('+K 100,000'), findsOneWidget);
  });

  testWidgets('take out over balance is blocked', (tester) async {
    final store = await _withSavings(tester, travel: true);
    await _openSavings(tester);
    await _tap(tester, find.byKey(const Key('take-out')));
    await tester.enterText(find.byKey(const Key('amount-field')), '300001');
    await tapAndSettle(tester, find.descendant(
        of: find.byKey(const Key('savings-part-picker')), matching: find.text('Travel')));
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(find.byType(LucentDialog), findsOneWidget);
    expect(find.text('Only K 300,000 in Travel'), findsOneWidget);
    expect(log, contains('HapticFeedbackType.heavyImpact'));
    expect(store.savingsBalances[_travel(store)], 300000);
    expect(store.savingsMoves.where((m) => m.amount == 300001), isEmpty);
  });

  testWidgets('history lists and deletes', (tester) async {
    final store = await _withSavings(tester, travel: true);
    await tester.runAsync(() => store.takeSavings(
        amount: 50000, partId: _travel(store), date: _now, note: 'Trip'));
    await tester.pumpAndSettle();
    await _openSavings(tester);
    final history = find.byKey(const Key('savings-history'));
    await tester.ensureVisible(history);
    expect(find.descendant(of: history, matching: find.text('Added · Starting amount')),
        findsOneWidget);
    expect(find.descendant(of: history, matching: find.text('Moved to Travel')), findsOneWidget);
    final took = find.descendant(of: history, matching: find.text('Took out from Travel · Trip'));
    expect(took, findsOneWidget);
    expect(find.descendant(of: history, matching: find.text('−K 50,000')), findsOneWidget);
    await _tap(tester, took);
    expect(find.byType(LucentDialog), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Delete'));
    expect(find.byType(LucentDialog), findsNothing);
    expect(store.savingsBalances[_travel(store)], 300000);
    expect(store.savingsTotal, 500000);
  });

  testWidgets('deleting warns when a part goes below zero', (tester) async {
    final store = await _withSavings(tester, travel: true);
    await tester.runAsync(() => store.takeSavings(amount: 250000, partId: _travel(store), date: _now));
    await tester.pumpAndSettle();
    await _openSavings(tester);
    final history = find.byKey(const Key('savings-history'));
    await _tap(tester, find.descendant(of: history, matching: find.text('Moved to Travel')));
    expect(find.text('Travel will be K 250,000 below zero.'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Cancel'));
    expect(store.savingsBalances[_travel(store)], 50000);
  });

  testWidgets('savings masked when hidden', (tester) async {
    final store = await _withSavings(tester, travel: true);
    await tester.runAsync(() => store.setHideAmounts(true));
    await tester.pumpAndSettle();
    final section = find.byKey(const Key('savings-section'));
    await tester.ensureVisible(section);
    expect(find.textContaining('500,000'), findsNothing);
    expect(find.textContaining('300,000'), findsNothing);
    expect(find.textContaining('200,000'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Amount hidden')), findsWidgets);
    expect(find.descendant(of: section, matching: find.byType(PixelMask)), findsNWidgets(2));
    await _openSavings(tester);
    expect(find.textContaining('500,000'), findsNothing);
    expect(find.textContaining('300,000'), findsNothing);
    expect(find.textContaining('200,000'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Amount hidden')), findsWidgets);
  });
}
