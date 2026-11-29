import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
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
