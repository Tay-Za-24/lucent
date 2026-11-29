// Renders the main screens in both themes to build/screenshots/.
// Not under test/, so the normal `flutter test` skips it. Run it with:
//   flutter test tool/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/goal.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/helpers.dart';

const _fonts = {
  'Geist': [
    'assets/fonts/geist/Geist-Regular.ttf',
    'assets/fonts/geist/Geist-Medium.ttf',
    'assets/fonts/geist/Geist-SemiBold.ttf',
  ],
  'Geist Mono': [
    'assets/fonts/geist/GeistMono-Regular.ttf',
    'assets/fonts/geist/GeistMono-Medium.ttf',
    'assets/fonts/geist/GeistMono-SemiBold.ttf',
  ],
  'Departure Mono': ['assets/fonts/departure-mono/DepartureMono-Regular.otf'],
};

final _boundary = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  final b = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    final f = File('build/screenshots/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

/// Fills the app with sample data for the screenshots.
Future<void> _seed(AppStore s) async {
  final transport = await s.addCategory('Transport', Kind.expense, 1);
  final personal = await s.addCategory('Personal use', Kind.expense, 5);
  final housing = await s.addCategory('Housing', Kind.expense, 2);
  final food = s.activeCategories(Kind.expense).firstWhere((c) => c.name == 'Food');
  final salary = s.activeCategories(Kind.income).firstWhere((c) => c.name == 'Salary');
  final today = DateTime.now();
  Future<void> spend(Category c, int amount, String note) => s.saveEntry(
    kind: Kind.expense,
    amount: amount,
    categoryId: c.id,
    date: today,
    note: note,
  );
  await s.saveEntry(
    kind: Kind.income,
    amount: 500000,
    categoryId: salary.id,
    date: today,
    note: 'Monthly pay',
  );
  await spend(food, 45000, 'Market');
  await spend(food, 20000, 'Lunch out');
  await spend(transport, 42000, 'Bus pass');
  await spend(personal, 42000, 'Gym and books');
  await spend(housing, 150000, 'Rent');
  // Limits at 65%, 84% and 105% of what was spent.
  await s.setBase(food.id, 100000);
  await s.setBase(transport.id, 50000);
  await s.setBase(personal.id, 40000);
  await s.setBase(salary.id, 500000);
  // Next month: housing split in two parts.
  final next = DateTime(s.currentMonth.year, s.currentMonth.month + 1);
  await s.setMonthAmount(
    housing.id,
    next,
    180000,
    parts: [(name: 'Rent', amount: 150000), (name: 'Electricity', amount: 30000)],
  );
  await s.setGoal(const SavingsGoal(GoalKind.amount, 200000));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final e in _fonts.entries) {
      final loader = FontLoader(e.key);
      for (final path in e.value) {
        loader.addFont(
          Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
        );
      }
      await loader.load();
    }
  });

  for (final theme in ['dark', 'light']) {
    testWidgets('screenshots: $theme', (tester) async {
      // Like openApp, but phone-sized (412x915 logical) and wrapped in a
      // RepaintBoundary so the whole app can be captured.
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      databaseFactory = databaseFactoryFfiNoIsolate;
      await tester.runAsync(() => databaseFactory.deleteDatabase(inMemoryDatabasePath));
      final store = (await tester.runAsync(
        () => AppStore.open(path: inMemoryDatabasePath),
      ))!;
      await tester.runAsync(
        () => store.setThemeMode(theme == 'dark' ? ThemeMode.dark : ThemeMode.light),
      );
      await tester.pumpWidget(
        RepaintBoundary(key: _boundary, child: LucentApp(store: store)),
      );
      await _shot(tester, '$theme-onboarding');

      await onboard(tester);
      await tester.runAsync(() => _seed(store));
      await tester.pumpAndSettle();

      await _shot(tester, '$theme-home');
      await tapAndSettle(tester, nav('Entries'));
      await _shot(tester, '$theme-entries');
      await tapAndSettle(tester, nav('Budgets'));
      await _shot(tester, '$theme-budgets');

      await tapAndSettle(tester, find.byKey(const Key('plan-ahead')));
      await _shot(tester, '$theme-plan');
      await tapAndSettle(tester, find.text('Housing'));
      await _shot(tester, '$theme-amount-dialog');
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();

      await tapAndSettle(tester, nav('History'));
      await _shot(tester, '$theme-history');
      await tapAndSettle(tester, nav('Settings'));
      await _shot(tester, '$theme-settings');
    });
  }
}
