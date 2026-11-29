import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show inMemoryDatabasePath;

import 'helpers.dart';

void main() {
  testWidgets('entry kind is a choice', (tester) async {
    await openApp(tester);
    await onboard(tester);
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    final seg = find.byType(ChoiceSegments<Kind>);
    expect(seg, findsOneWidget);
    expect(find.descendant(of: seg, matching: find.text('Expense')), findsOneWidget);
    expect(find.descendant(of: seg, matching: find.text('Income')), findsOneWidget);
    log.clear();
    await tapAndSettle(tester, find.descendant(of: seg, matching: find.text('Income')));
    expect(log, contains('HapticFeedbackType.selectionClick'));
  });

  testWidgets('category chips are keycaps', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() => store.addCategory('Rent', Kind.expense, 3));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    expect(find.ancestor(of: find.text('Food'), matching: find.byType(Keycap)), findsOneWidget);
    Finder selected() => find.byWidgetPredicate((w) => w is Keycap && w.selected);
    Finder selectedSemantics() => find.descendant(
          of: selected(),
          matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.selected == true),
        );
    expect(selected(), findsNothing);
    await tapAndSettle(tester, find.text('Food'));
    expect(selected(), findsOneWidget);
    expect(find.descendant(of: selected(), matching: find.text('Food')), findsOneWidget);
    expect(selectedSemantics(), findsOneWidget);
    await tapAndSettle(tester, find.text('Rent'));
    expect(selected(), findsOneWidget);
    expect(find.descendant(of: selected(), matching: find.text('Rent')), findsOneWidget);
    expect(find.descendant(of: selected(), matching: find.text('Food')), findsNothing);
    expect(selectedSemantics(), findsOneWidget);
  });

  testWidgets('valid category and goal saves tick medium once', (tester) async {
    await openApp(tester);
    await onboard(tester);
    final log = captureHaptics(tester);
    int medium() => log.where((h) => h == 'HapticFeedbackType.mediumImpact').length;
    Future<void> save() async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Categories'));
    await tapAndSettle(tester, find.byTooltip('Add category'));
    await tester.enterText(field('Name'), 'Rent');
    log.clear();
    await save();
    expect(medium(), 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Home'));
    await tapAndSettle(tester, find.text('Set goal'));
    await tester.enterText(find.byKey(const Key('goal-value')), '5000');
    log.clear();
    await save();
    expect(medium(), 1);
  });

  testWidgets('archive is a choice', (tester) async {
    await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Categories'));
    await tapAndSettle(tester, find.text('Food'));
    final seg = find.byType(ChoiceSegments<bool>);
    expect(seg, findsOneWidget);
    expect(find.descendant(of: seg, matching: find.text('Active')), findsOneWidget);
    expect(find.descendant(of: seg, matching: find.text('Archived')), findsOneWidget);
    expect(find.text('Hidden when adding entries'), findsOneWidget);
    await tapAndSettle(tester, find.descendant(of: seg, matching: find.text('Archived')));
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    // Re-read from the database: the in-memory object changes before the write.
    final reopened =
        (await tester.runAsync(() => AppStore.open(path: inMemoryDatabasePath)))!;
    expect(reopened.categories.firstWhere((c) => c.name == 'Food').archived, isTrue);
  });

  testWidgets('blocked save ticks heavy', (tester) async {
    await openApp(tester);
    await onboard(tester);
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    log.clear();
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save').last);
    expect(log, contains('HapticFeedbackType.heavyImpact'));
    expect(find.text('Enter an amount greater than zero'), findsWidgets);
  });
}
