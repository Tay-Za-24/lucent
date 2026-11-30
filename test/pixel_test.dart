import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/theme.dart';
import 'package:lucent/widgets/pixel.dart';

Widget host(Widget child, {bool reduce = false}) => MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );

void main() {
  test('notch border cuts square corners', () {
    final p = const PixelNotchBorder(notch: 4)
        .getOuterPath(const Rect.fromLTWH(0, 0, 40, 20));
    expect(p.contains(const Offset(1, 1)), isFalse);
    expect(p.contains(const Offset(5, 1)), isTrue);
    expect(p.contains(const Offset(1, 5)), isTrue);
    expect(p.contains(const Offset(20, 10)), isTrue);
  });

  test('icon grids are 12 by 12', () {
    const all = [
      PixelIcons.home, PixelIcons.entries, PixelIcons.budgets,
      PixelIcons.history, PixelIcons.settings, PixelIcons.eye,
      PixelIcons.eyeOff, PixelIcons.plus, PixelIcons.close,
      PixelIcons.chevronLeft, PixelIcons.chevronRight, PixelIcons.trash,
      PixelIcons.calendar, PixelIcons.edit, PixelIcons.savings,
    ];
    expect(all.length, 15);
    for (final g in all) {
      expect(g.rows.length, 12);
      for (final r in g.rows) {
        expect(r.length, 12);
      }
    }
  });

  testWidgets('pixel icon snaps cells to device pixels', (tester) async {
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const PixelIcon(PixelIcons.home, size: 16)));
    final cell = PixelIcon.snappedCell(16, 2.75);
    expect((cell * 2.75) % 1, closeTo(0, 1e-9));
    expect(cell, lessThanOrEqualTo(16 / 12));
    expect(find.byType(PixelIcon), findsOneWidget);
  });

  test('dither steps', () {
    expect(ditherStep(0.5), 0.5);
    expect(ditherStep(0.51), 0.5);
    expect(ditherStep(0.99), 11 / 12);
    expect(ditherStep(1), 1);
  });

  test('meter colours', () {
    final c = LucentColors.dark;
    expect(meterColor(c, 79), c.accent);
    expect(meterColor(c, 80), c.caution);
    expect(meterColor(c, 100), c.caution);
    expect(meterColor(c, 100.5), c.over);
  });

  testWidgets('dither bar reaches its value in 480ms', (tester) async {
    await tester.pumpWidget(host(const SizedBox(
        width: 200, child: DitherBar(percent: 60))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    final s = tester.state<DitherBarState>(find.byType(DitherBar));
    expect(s.shown, greaterThan(0));
    expect(s.shown, lessThan(0.6));
    expect((s.shown / 0.05 - (s.shown / 0.05).round()).abs(), lessThan(1e-9));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.shown, closeTo(0.6, 1e-12));
  });

  testWidgets('dither bar is still under reduced motion', (tester) async {
    await tester.pumpWidget(host(
        const SizedBox(width: 200, child: DitherBar(percent: 60)),
        reduce: true));
    final s = tester.state<DitherBarState>(find.byType(DitherBar));
    expect(s.shown, closeTo(0.6, 1e-12));
  });

  testWidgets('crystal glint plays once', (tester) async {
    await tester.pumpWidget(host(const PixelCrystal(glint: false)));
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    await tester.pumpWidget(host(const PixelCrystal(glint: true)));
    await tester.pump();
    expect(find.byKey(const Key('crystal-glint')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
    await tester.pumpWidget(host(const PixelCrystal(glint: true)));
    await tester.pump();
    expect(find.byKey(const Key('crystal-glint')), findsNothing);
  });

  testWidgets('mask has no digits and is sized', (tester) async {
    final style = LucentText.of(LucentColors.dark).bodyAmount;
    await tester.pumpWidget(host(PixelMask(chars: 5, style: style)));
    await tester.pump(const Duration(milliseconds: 200));
    final tp = TextPainter(
        text: TextSpan(text: '0', style: style),
        textDirection: TextDirection.ltr)
      ..layout();
    final size = tester.getSize(find.byType(PixelMask));
    expect(size.width, closeTo(5 * tp.width, 0.5));
    expect(find.byType(Text), findsNothing);
    expect(size.height, closeTo(style.fontSize! * 0.72, 0.5));
  });

  test('mask dissolve has four distinct steps', () {
    final n = [for (var s = 1; s <= 4; s++) PixelMask.litCellsAtStep(8, 8, s)];
    expect(n[0], lessThan(n[1]));
    expect(n[1], lessThan(n[2]));
    expect(n[2], lessThan(n[3]));
    expect(n[3], 32); // every checker cell of an 8x8 grid
  });
}
