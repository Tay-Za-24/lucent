import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/screens/budgets.dart';
import 'package:lucent/widgets/budget_ring.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:lucent/widgets/pixel.dart';

import 'helpers.dart';

const _medium = 'HapticFeedbackType.mediumImpact';

/// Plain text of every RichText under [root].
List<String> _plain(WidgetTester tester, Finder root) => [
      for (final w in tester.widgetList<RichText>(
          find.descendant(of: root, matching: find.byType(RichText))))
        w.text.toPlainText(includePlaceholders: false),
    ];

void _small(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.6;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('entry form has an app-bar Save as well as the bottom one', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final haptics = captureHaptics(tester);
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    final bar = find.descendant(
        of: find.byType(AppBar), matching: find.widgetWithText(LucentButton, 'Save'));
    expect(bar, findsOneWidget);
    expect(find.widgetWithText(LucentButton, 'Save'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).first, '250');
    await tapAndSettle(tester, find.text('Food'));
    haptics.clear();
    await tester.runAsync(() async {
      await tester.tap(bar);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(store.totalOut, 250);
    expect(find.text('New entry'), findsNothing);
    // One medium tick, after the write.
    expect(haptics.where((h) => h == _medium).length, 1);
  });

  testWidgets('note field keeps the 0.6.0 label; typed amount is display size', (tester) async {
    await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    expect(find.text('NOTE (OPTIONAL)'), findsOneWidget);
    final tf = tester.widget<TextField>(find.byType(TextField).first);
    expect(tf.style!.fontSize, 40);
  });

  testWidgets('entry form with a long amount fits 320dp at 1.6x', (tester) async {
    await openApp(tester);
    await onboard(tester);
    _small(tester);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    await tester.enterText(find.byType(TextField).first, '123456789012');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden amounts: budgets caption, ring and later-change note use masks',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.categories.firstWhere((c) => c.name == 'Food');
    final next = DateTime(store.currentMonth.year, store.currentMonth.month + 1);
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.expense, amount: 700, categoryId: food.id, date: DateTime.now());
      await store.setBase(food.id, 6000);
      await store.setBase(food.id, 3000, from: next);
      await store.setHideAmounts(true);
    });
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Budgets'));
    expect(find.descendant(of: find.byType(BudgetsScreen), matching: find.byType(PixelMask)),
        findsWidgets);
    for (final t in _plain(tester, find.byType(BudgetsScreen))) {
      expect(t.contains('•'), isFalse, reason: t);
    }
    // Ring mode: the semantics label is spoken, never bullets.
    await tester.runAsync(() => store.setBudgetDisplay(BudgetDisplay.ring));
    await tester.pumpAndSettle();
    final ring = tester.getSemantics(find.byType(BudgetRing));
    expect(ring.label, contains('Amount hidden'));
    expect(ring.label.contains('•'), isFalse);
    await tester.runAsync(() => store.setBudgetDisplay(BudgetDisplay.bars));
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.text('Food'));
    final dialog = find.byType(LucentDialog);
    expect(find.descendant(of: dialog, matching: find.byType(PixelMask)), findsWidgets);
    expect(_plain(tester, dialog).where((t) => t.contains('This replaces')), isNotEmpty);
    for (final t in _plain(tester, dialog)) {
      expect(t.contains('•'), isFalse, reason: t);
    }
    semantics.dispose();
  });

  testWidgets('part amount fields carry the currency prefix, fit 320dp at 1.6x',
      (tester) async {
    await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    await tapAndSettle(tester, find.text('Food'));
    await tester.enterText(find.byKey(const Key('amount-field')), '300000');
    await tester.pump();
    _small(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('add-part')));
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    final box = find.ancestor(
        of: find.byKey(const Key('part-amount-0')), matching: find.byType(LucentField));
    expect(find.descendant(of: box, matching: find.text('K')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uppercase label roles are read in sentence case; dialog names itself',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await openApp(tester);
    await onboard(tester);
    expect(find.text('SAVINGS GOAL'), findsOneWidget);
    expect(find.bySemanticsLabel('Savings goal'), findsOneWidget);
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Currency symbol'));
    final title = tester.getSemantics(find.text('Currency symbol').last);
    expect(title.label, 'Currency symbol');
    expect(title.flagsCollection.isHeader, isTrue);
    expect(title.flagsCollection.namesRoute, isTrue);
    semantics.dispose();
  });

  testWidgets('currency Save ticks only when the symbol changes', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final haptics = captureHaptics(tester);
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Currency symbol'));
    haptics.clear();
    await tapAndSettle(tester, find.text('Save'));
    expect(haptics, isEmpty);
    expect(find.byType(LucentDialog), findsNothing);
    await tapAndSettle(tester, find.text('Currency symbol'));
    await tester.enterText(find.byType(TextField), 'Z');
    haptics.clear();
    await tapAndSettle(tester, find.text('Save'));
    expect(store.currency, 'Z');
    expect(haptics.where((h) => h == _medium).length, 1);
  });

  testWidgets('colour swatch taps tick as a choice', (tester) async {
    await openApp(tester);
    await onboard(tester);
    final haptics = captureHaptics(tester);
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Categories'));
    await tapAndSettle(tester, find.byTooltip('Add category'));
    haptics.clear();
    await tapAndSettle(tester, find.bySemanticsLabel('Color 3'));
    expect(haptics, ['HapticFeedbackType.selectionClick']);
  });
}
