import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  _addOnboardingTests();
  testWidgets('every tab lays out at 320x640 with 1.6x text', (tester) async {
    await openApp(tester);
    await onboard(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final tab in ['Home', 'Entries', 'Budgets', 'History', 'Settings']) {
      await tapAndSettle(tester, nav(tab));
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}

void _small(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.6;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void _addOnboardingTests() {
  testWidgets('onboarding lays out at 320x640 with 1.6x text', (tester) async {
    await openApp(tester);
    _small(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapAndSettle(tester, find.text('Get started'));
    expect(tester.takeException(), isNull);
    await tapAndSettle(tester, find.text('Continue'));
    expect(tester.takeException(), isNull);
    for (final (name, first) in [('Food', true), ('Salary', false)]) {
      // The income section is built lazily: scroll the body down to it first.
      if (!first) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      final add = first ? find.text('Add').first : find.text('Add').last;
      await tester.ensureVisible(add);
      await tester.pump();
      await tapAndSettle(tester, add);
      expect(tester.takeException(), isNull);
      await tester.enterText(field('Name'), name);
      await tapAndSettle(tester, find.text('Save'));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Start using Lucent'), findsOneWidget);
  });
}
