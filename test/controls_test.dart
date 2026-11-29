import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/theme.dart';
import 'package:lucent/widgets/common.dart';
import 'package:lucent/widgets/controls.dart';
import 'package:lucent/widgets/pixel.dart';

import 'helpers.dart';

Widget host(Widget child, {double scale = 1}) => MaterialApp(
      theme: buildTheme(Brightness.light),
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
    );

void main() {
  testWidgets('keycap press drops and ticks', (tester) async {
    final log = captureHaptics(tester);
    var taps = 0;
    await tester.pumpWidget(host(LucentButton('Save', onPressed: () => taps++)));
    final rest = tester.getTopLeft(find.text('Save'));
    final g = await tester.startGesture(tester.getCenter(find.text('Save')));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Save')) - rest, const Offset(0, 3));
    expect(log, ['HapticFeedbackType.lightImpact']);
    await g.up();
    await tester.pump();
    expect(taps, 1);
    expect(tester.getTopLeft(find.text('Save')), rest);
  });

  testWidgets('disabled keycap is silent', (tester) async {
    final log = captureHaptics(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const LucentButton('Save', onPressed: null)));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(log, isEmpty);
    expect(
        tester.getSemantics(find.text('Save')),
        matchesSemantics(
            label: 'Save',
            isButton: true,
            hasEnabledState: true,
            isEnabled: false));
    handle.dispose();
  });

  testWidgets('enter activates a focused keycap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(LucentButton('Save', onPressed: () => taps++)));
    Focus.of(tester.element(find.text('Save'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('medium haptic when asked', (tester) async {
    final log = captureHaptics(tester);
    await tester.pumpWidget(host(
        LucentButton('Save', haptic: Haptic.medium, onPressed: () {})));
    await tester.tap(find.text('Save'));
    expect(log, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('choice changes once with a selection click', (tester) async {
    final log = captureHaptics(tester);
    final changes = <int>[];
    await tester.pumpWidget(host(SizedBox(
      width: 300,
      child: ChoiceSegments<int>(
        options: const [
          ChoiceOption(0, label: 'Expense', key: Key('o0')),
          ChoiceOption(1, label: 'Income', key: Key('o1')),
        ],
        value: 0,
        onChanged: changes.add,
      ),
    )));
    await tester.tap(find.byKey(const Key('o0')));
    expect(changes, isEmpty);
    expect(log, isEmpty);
    await tester.tap(find.byKey(const Key('o1')));
    expect(changes, [1]);
    expect(log, ['HapticFeedbackType.selectionClick']);
  });

  testWidgets('field inner TextField draws no border of its own', (tester) async {
    await tester.pumpWidget(host(const SizedBox(
        width: 300, child: LucentField(label: 'Name', fieldKey: Key('f')))));
    final d = tester.widget<TextField>(find.byKey(const Key('f'))).decoration!;
    expect(d.isCollapsed, isTrue);
    expect(d.filled, isFalse);
    for (final b in [
      d.border,
      d.enabledBorder,
      d.focusedBorder,
      d.errorBorder,
      d.focusedErrorBorder,
      d.disabledBorder,
    ]) {
      expect(b, InputBorder.none);
    }
    // The themed OutlineInputBorder must not be painted.
    final box = tester.renderObject(find.descendant(
        of: find.byKey(const Key('f')), matching: find.byType(InputDecorator)));
    expect(box.toStringDeep(), isNot(contains('OutlineInputBorder')));
  });

  testWidgets('field label sits above the box', (tester) async {
    await tester.pumpWidget(host(const SizedBox(
        width: 300,
        child: LucentField(label: 'Name', fieldKey: Key('f'), helper: 'Helper'))));
    expect(tester.getTopLeft(find.text('NAME')).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('f'))).dy));
    expect(find.text('Helper'), findsOneWidget);
    await tester.pumpWidget(host(const SizedBox(
        width: 300,
        child: LucentField(
            label: 'Name',
            fieldKey: Key('f'),
            helper: 'Helper',
            error: 'Enter a name.'))));
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Helper'), findsNothing);
  });

  testWidgets('masked text swaps the sentinel', (tester) async {
    final handle = tester.ensureSemantics();
    final style = LucentText.of(LucentColors.light).item;
    await tester.pumpWidget(host(
        MaskedText('K ••••• of K ••••• spent',
            style: style)));
    expect(find.byType(PixelMask), findsNWidgets(2));
    final plain = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText(includePlaceholders: false))
        .join();
    expect(plain.contains('•'), isFalse);
    expect(find.bySemanticsLabel('K Amount hidden of K Amount hidden spent'),
        findsOneWidget);
    await tester.pumpWidget(host(MaskedText('••%', style: style)));
    expect(find.byType(PixelMask), findsOneWidget);
    expect(tester.widget<PixelMask>(find.byType(PixelMask)).chars, 2);
    handle.dispose();
  });

  testWidgets('no overflow at 320dp and 1.6x', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.6)),
        child: w!,
      ),
      home: Scaffold(
        body: LucentDialog(
          title: 'Personal use · December 2026',
          content: ChoiceSegments<int>(
            options: const [
              ChoiceOption(0, label: 'Only', detail: 'December 2026'),
              ChoiceOption(1, label: 'Usual', detail: 'December 2026 on'),
            ],
            value: 0,
            onChanged: (_) {},
          ),
          actions: [
            LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () {}),
            LucentButton('Save', kind: KeycapKind.primary, onPressed: () {}),
          ],
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab bar selects with a click', (tester) async {
    final log = captureHaptics(tester);
    final changes = <int>[];
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        bottomNavigationBar: PixelTabBar(
          tabs: const [
            PixelTab(PixelIcons.home, 'Home'),
            PixelTab(PixelIcons.entries, 'Entries'),
            PixelTab(PixelIcons.budgets, 'Budgets'),
            PixelTab(PixelIcons.history, 'History'),
            PixelTab(PixelIcons.settings, 'Settings'),
          ],
          index: 0,
          onChanged: changes.add,
        ),
      ),
    ));
    await tester.tap(find.text('ENTRIES'));
    expect(changes, [1]);
    expect(log, ['HapticFeedbackType.selectionClick']);
  });

  testWidgets('tree draws one row per item', (tester) async {
    await tester.pumpWidget(host(const TreeList(
        items: [TreeItem('Rent'), TreeItem('Food')])));
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(TreeList), matching: find.byType(CustomPaint)),
        findsWidgets);
  });

  testWidgets('icon button survives unbounded width', (tester) async {
    await tester.pumpWidget(host(Row(children: [
      LucentButton('Add a part', icon: PixelIcons.plus, onPressed: () {}),
    ])));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(host(SizedBox(
      height: 80,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        LucentButton('Add a part', icon: PixelIcons.plus, onPressed: () {}),
      ]),
    )));
    expect(tester.takeException(), isNull);
  });

  testWidgets('icon button label wraps when width is bounded', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(
        SizedBox(
          width: 120,
          child: LucentButton('Add another part here',
              icon: PixelIcons.plus, expand: true, onPressed: () {}),
        )));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('Add another part here')).height,
        greaterThan(20));
  });

  testWidgets('field announces its label and box taps focus', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const SizedBox(
        width: 300,
        child: LucentField(label: 'Name', fieldKey: Key('f'), prefix: 'K'))));
    expect(tester.getSemantics(find.byKey(const Key('f'))).label,
        contains('Name'));
    await tester.tap(find.text('K'));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('f'))).focusNode!.hasFocus,
        isTrue);
    handle.dispose();
  });

  testWidgets('masked text handles both sentinels', (tester) async {
    final style = LucentText.of(LucentColors.light).item;
    await tester.pumpWidget(
        host(MaskedText('K \u2022\u2022\u2022\u2022\u2022 \u00b7 \u2022\u2022%', style: style)));
    final masks =
        tester.widgetList<PixelMask>(find.byType(PixelMask)).map((m) => m.chars);
    expect(masks, [5, 2]);
  });
}
