import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/theme.dart';
import 'package:lucent/main.dart';
import 'package:lucent/screens/home.dart';
import 'package:lucent/widgets/common.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:lucent/widgets/pixel.dart';

import 'helpers.dart';

/// Plain text of every RichText under [root].
List<String> _plainTexts(WidgetTester tester, Finder root) => [
      for (final w in tester.widgetList<RichText>(
          find.descendant(of: root, matching: find.byType(RichText))))
        w.text.toPlainText(),
    ];

void main() {
  testWidgets('eye toggle ticks and masks', (tester) async {
    final haptics = captureHaptics(tester);
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.activeCategories(Kind.expense).first.id;
    final salary = store.activeCategories(Kind.income).first.id;
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.income, amount: 123456, categoryId: salary, date: DateTime.now());
      await store.saveEntry(
          kind: Kind.expense, amount: 4321, categoryId: food, date: DateTime.now());
      await store.setBase(food, 50000);
    });
    await tester.pumpAndSettle();
    haptics.clear();
    await tapAndSettle(tester, find.byKey(const Key('toggle-amounts')));
    expect(haptics, contains('HapticFeedbackType.lightImpact'));
    expect(find.byType(PixelMask), findsWidgets);
    final month = _monthTitle(store.month);
    final texts = _plainTexts(tester, find.byType(HomeScreen))
        .where((t) => t != month)
        .toList();
    expect(texts, isNotEmpty);
    for (final t in texts) {
      expect(RegExp(r'\d').hasMatch(t), isFalse, reason: t);
    }
  });

  testWidgets('goal reached glints once', (tester) async {
    final haptics = captureHaptics(tester);
    final store = await openApp(tester);
    await onboard(tester);
    final salary = store.activeCategories(Kind.income).first.id;
    haptics.clear(); // only count haptics after setup
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.income, amount: 100000, categoryId: salary, date: DateTime.now());
      await store.setGoal(const SavingsGoal(GoalKind.amount, 1000));
    });
    await tester.pump();
    expect(find.byKey(const Key('crystal-glint')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tapAndSettle(tester, nav('Entries'));
    await tapAndSettle(tester, nav('Home'));
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    // A fresh tree remounts Home's GoalRow; the store remembers the month.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(LucentApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Goal reached'), findsOneWidget);
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    expect(haptics.where((h) => h == 'HapticFeedbackType.mediumImpact').length, 1);
  });

  testWidgets('goal reached from the Entries tab glints once, on Home', (tester) async {
    final haptics = captureHaptics(tester);
    final store = await openApp(tester);
    await onboard(tester);
    await tester.runAsync(() => store.setGoal(const SavingsGoal(GoalKind.amount, 1000)));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, nav('Entries'));
    await tapAndSettle(tester, find.byTooltip('Add entry'));
    await tapAndSettle(tester, find.text('Income'));
    await tester.enterText(find.byType(TextField).first, '5000');
    await tapAndSettle(tester, find.text('Salary'));
    haptics.clear();
    await tapAndSettle(tester, find.widgetWithText(LucentButton, 'Save').last);
    // Back on Entries: Home is off-screen, so nothing glinted or ticked yet.
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    expect(store.glintedMonth, isNull);
    await tester.tap(nav('Home'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('crystal-glint')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    // The save's own medium tick plus exactly one for the goal.
    expect(haptics.where((h) => h == 'HapticFeedbackType.mediumImpact').length, 2);
  });

  testWidgets('goal bar and percent stay accent at 85% or more', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final salary = store.activeCategories(Kind.income).first.id;
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.income, amount: 100000, categoryId: salary, date: DateTime.now());
      await store.setGoal(const SavingsGoal(GoalKind.amount, 110000));
    });
    await tester.pumpAndSettle();
    final accent = Theme.of(tester.element(find.byType(HomeScreen))).extension<LucentColors>()!.accent;
    final bar = tester.widget<DitherBar>(
        find.descendant(of: find.byType(GoalRow), matching: find.byType(DitherBar)));
    expect(bar.percent, greaterThanOrEqualTo(85));
    expect(bar.color, accent);
    final pct = tester.widget<Text>(find.descendant(
        of: find.byType(GoalRow),
        matching: find.byWidgetPredicate(
            (w) => w is Text && RegExp(r'^\d+%$').hasMatch(w.data ?? ''))));
    expect(pct.style?.color, accent);
  });

  testWidgets('zero limit with spend: full over bar, no percent', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.activeCategories(Kind.expense).first.id;
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.expense, amount: 500, categoryId: food, date: DateTime.now());
      await store.setBase(food, 0);
    });
    await tester.pumpAndSettle();
    expect(find.byType(BudgetRow), findsOneWidget);
    final bar = tester.widget<DitherBar>(find.byType(DitherBar));
    expect(bar.percent, greaterThan(100));
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('Over by'), findsOneWidget);
  });

  testWidgets('home fits 320dp at 1.6x', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final food = store.activeCategories(Kind.expense).first.id;
    final salary = store.activeCategories(Kind.income).first.id;
    await tester.runAsync(() async {
      await store.saveEntry(
          kind: Kind.income, amount: 123456789, categoryId: salary, date: DateTime.now());
      await store.saveEntry(
          kind: Kind.expense, amount: 60000, categoryId: food, date: DateTime.now());
      await store.addCategory('Transport', Kind.expense, 3);
      await store.addCategory('Personal use and other things', Kind.expense, 5);
      for (final c in store.activeCategories(Kind.expense)) {
        await store.setBase(c.id, 50000);
      }
      await store.setGoal(const SavingsGoal(GoalKind.percent, 90));
    });
    await tester.pumpAndSettle();
    // The other tabs share the app's IndexedStack and are restyled by later
    // tasks, so lay out Home alone.
    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const Scaffold(body: HomeScreen()),
      ),
    ));
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetRow), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

String _monthTitle(DateTime m) {
  const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December'];
  return '${names[m.month - 1]} ${m.year}';
}
