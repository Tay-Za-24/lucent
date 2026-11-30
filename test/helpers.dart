import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/store.dart';
import 'package:lucent/main.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens the app on a fresh in-memory database, phone-sized. [now] fixes the
/// store's clock.
Future<AppStore> openApp(WidgetTester tester, {DateTime? now}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  databaseFactory = databaseFactoryFfiNoIsolate;
  // Each test starts from an empty database (the in-memory one is cached).
  await tester.runAsync(() => databaseFactory.deleteDatabase(inMemoryDatabasePath));
  final store = (await tester.runAsync(() => AppStore.open(path: inMemoryDatabasePath, clock: now == null ? null : () => now)))!;
  await tester.pumpWidget(LucentApp(store: store));
  return store;
}

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder nav(String label) =>
    find.descendant(of: find.byType(PixelTabBar), matching: find.text(label.toUpperCase()));

/// The TextField inside the LucentField labelled [label].
Finder field(String label) => find.descendant(
      of: find.ancestor(
          of: find.text(label.toUpperCase()), matching: find.byType(LucentField)),
      matching: find.byType(TextField),
    );

/// Records `HapticFeedback.*` calls made while [tester] runs.
List<String> captureHaptics(WidgetTester tester) {
  final log = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') log.add(call.arguments as String);
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));
  return log;
}

/// Goes through onboarding creating "Food" (expense) and "Salary" (income).
Future<void> onboard(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Get started'));
  await tapAndSettle(tester, find.text('Continue'));
  await tapAndSettle(tester, find.text('Add').first);
  await tester.enterText(field('Name'), 'Food');
  await tapAndSettle(tester, find.text('Save'));
  await tapAndSettle(tester, find.text('Add').last);
  await tester.enterText(field('Name'), 'Salary');
  await tapAndSettle(tester, find.text('Save'));
  await tapAndSettle(tester, find.text('Start using Lucent'));
}
