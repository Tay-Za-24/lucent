import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('currency symbol is limited to 5 characters', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text('Currency symbol'));
    await tester.enterText(find.byType(TextField), 'ABCDEFGH');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'ABCDE');
    await tapAndSettle(tester, find.text('Save'));
    expect(store.currency, 'ABCDE');
  });

  testWidgets('cancelling the decimals dialog changes nothing', (tester) async {
    final store = await openApp(tester);
    await onboard(tester);
    final before = store.decimals;
    await tapAndSettle(tester, nav('Settings'));
    await tapAndSettle(tester, find.text(before == 0 ? '2' : '0'));
    expect(find.text('Cancel'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));
    expect(store.decimals, before);
  });
}
