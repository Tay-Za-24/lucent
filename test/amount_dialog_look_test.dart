import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/theme.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:lucent/widgets/pixel.dart';

import 'helpers.dart';

Category foodOf(AppStore store) =>
    store.categories.firstWhere((c) => c.name == 'Food');

Future<AppStore> openDialog(WidgetTester tester) async {
  final store = await openApp(tester);
  await onboard(tester);
  await tapAndSettle(tester, nav('Budgets'));
  await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
  await tapAndSettle(tester, find.text('Food'));
  return store;
}

Finder box(String key) =>
    find.ancestor(of: find.byKey(Key(key)), matching: find.byType(LucentField));

Future<void> amount(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('amount-field')), text);
  await tester.pump();
}

Color remainderColor(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const Key('split-remainder')),
        matching: find.byType(Text),
      ),
    )
    .style!
    .color!;

String remainderText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const Key('split-remainder')),
        matching: find.byType(Text),
      ),
    )
    .data!;

LucentColors colors(WidgetTester tester) =>
    tester.element(find.byType(LucentDialog)).colors;

void main() {
  testWidgets('blocks are 24 apart', (tester) async {
    await openDialog(tester);
    final gap =
        tester.getTopLeft(find.byType(ChoiceSegments<bool>)).dy -
        tester.getBottomLeft(box('amount-field')).dy;
    expect(gap, 24);
  });

  testWidgets('part rows are 12 apart', (tester) async {
    await openDialog(tester);
    await amount(tester, '1000');
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    final gap =
        tester.getTopLeft(box('part-name-1')).dy -
        tester.getBottomLeft(box('part-name-0')).dy;
    expect(gap, 12);
  });

  testWidgets('split header shows the remainder', (tester) async {
    await openDialog(tester);
    await amount(tester, '100000');
    expect(find.text('SPLIT'), findsOneWidget);
    expect(find.byKey(const Key('split-remainder')), findsNothing);
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tester.enterText(find.byKey(const Key('part-amount-0')), '30000');
    await tester.pump();
    expect(remainderText(tester), 'Not split yet K 70,000');
    expect(remainderColor(tester), colors(tester).ink2);
    await tester.enterText(find.byKey(const Key('part-amount-0')), '100000');
    await tester.pump();
    expect(remainderText(tester), 'Fully split');
    expect(remainderColor(tester), colors(tester).accent);
    await tester.enterText(find.byKey(const Key('part-amount-0')), '110000');
    await tester.pump();
    expect(remainderText(tester), 'Over by K 10,000');
    expect(remainderColor(tester), colors(tester).over);
  });

  testWidgets('split hidden while empty', (tester) async {
    await openDialog(tester);
    expect(find.text('SPLIT'), findsNothing);
    expect(find.byKey(const Key('add-part')), findsNothing);
    await amount(tester, '5');
    expect(find.text('SPLIT'), findsOneWidget);
    await amount(tester, '');
    expect(find.text('SPLIT'), findsNothing);
    expect(find.byKey(const Key('add-part')), findsNothing);
  });

  testWidgets('bad part blocks save with a heavy tick', (tester) async {
    await openDialog(tester);
    await amount(tester, '1000');
    await tapAndSettle(tester, find.byKey(const Key('add-part')));
    await tester.enterText(find.byKey(const Key('part-amount-0')), '100');
    await tester.pump();
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(log, ['HapticFeedbackType.heavyImpact']);
    expect(find.byType(LucentDialog), findsOneWidget);
    expect(
      find.descendant(
        of: box('part-name-0'),
        matching: find.text('Enter a name'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('good save ticks medium', (tester) async {
    await openDialog(tester);
    await amount(tester, '1000');
    final log = captureHaptics(tester);
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save'));
    expect(log, ['HapticFeedbackType.mediumImpact']);
    expect(find.byType(LucentDialog), findsNothing);
  });

  testWidgets('amount field has focus on open', (tester) async {
    await openDialog(tester);
    final editable = tester.state<EditableTextState>(
      find.descendant(
        of: find.byKey(const Key('amount-field')),
        matching: find.byType(EditableText),
      ),
    );
    expect(FocusManager.instance.primaryFocus, editable.widget.focusNode);
  });

  testWidgets('dialog fits 320dp at 1.6x with 3 parts', (tester) async {
    await openDialog(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await amount(tester, '300000');
    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.byKey(const Key('add-part')));
      await tapAndSettle(tester, find.byKey(const Key('add-part')));
      await tester.ensureVisible(find.byKey(Key('part-name-$i')));
      await tester.enterText(find.byKey(Key('part-name-$i')), 'Part $i');
      await tester.enterText(find.byKey(Key('part-amount-$i')), '1000$i');
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('plan arrows disabled at the ends', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    final handle = tester.ensureSemantics();
    bool enabled(String tip) {
      final state = tester
          .getSemantics(find.bySemanticsLabel(tip))
          .getSemanticsData()
          .flagsCollection
          .isEnabled;
      expect(state, isNot(Tristate.none));
      return state == Tristate.isTrue;
    }
    await tapAndSettle(tester, find.byTooltip('Previous month'));
    final log = captureHaptics(tester);
    expect(enabled('Previous month'), isFalse);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(log, isEmpty);
    for (var i = 0; i < 12; i++) {
      await tapAndSettle(tester, find.byTooltip('Next month'));
    }
    expect(enabled('Next month'), isFalse);
    log.clear();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(log, isEmpty);
    expect(store.currentMonth.year, greaterThan(2000));
    handle.dispose();
  });

  testWidgets('plan tree masks', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() async {
      await store.setBase(
        foodOf(store).id,
        200000,
        parts: [
          (name: 'Books', amount: 100000),
          (name: 'Snacks', amount: 100000),
        ],
      );
      await store.setHideAmounts(true);
    });
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    expect(find.byType(TreeList), findsOneWidget);
    final tree = tester.widget<TreeList>(find.byType(TreeList));
    expect(tree.items.length, 2);
    expect(find.byType(PixelMask), findsWidgets);
    final text = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText(includePlaceholders: false))
        .join(' ');
    final year =
        '${DateTime(store.currentMonth.year, store.currentMonth.month + 1).year}';
    final digits = RegExp(r'\d+').allMatches(text).map((m) => m.group(0)!);
    expect(digits.where((d) => d != year), isEmpty);
  });

  testWidgets('Budgets tab fits 320dp at 1.6x', (tester) async {
    await openApp(tester);
    await onboard(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tapAndSettle(tester, nav('Budgets'));
    expect(find.byKey(const Key('plan-ahead')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Use usual masks the amount when hidden', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final next = DateTime(store.currentMonth.year, store.currentMonth.month + 1);
    await tester.runAsync(() async {
      await store.setBase(foodOf(store).id, 6000);
      await store.setMonthAmount(foodOf(store).id, next, 100);
      await store.setHideAmounts(true);
    });
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Budgets'));
    await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
    await tapAndSettle(tester, find.text('Food'));
    final btn = find.ancestor(
        of: find.textContaining('Use usual', findRichText: true),
        matching: find.byType(LucentButton));
    expect(btn, findsOneWidget);
    expect(find.descendant(of: btn, matching: find.byType(PixelMask)), findsOneWidget);
    final plain = tester
        .widgetList<RichText>(find.descendant(of: btn, matching: find.byType(RichText)))
        .map((r) => r.text.toPlainText(includePlaceholders: false))
        .join();
    expect(plain.contains('\u2022'), isFalse);
  });
}
