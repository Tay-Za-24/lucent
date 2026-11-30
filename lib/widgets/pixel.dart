import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A rectangle with a square `notch x notch` cut from each corner.
class PixelNotchBorder extends OutlinedBorder {
  const PixelNotchBorder({this.notch = 2, super.side});

  final double notch;

  Path _path(Rect r) {
    final n = math.min(notch, math.min(r.width, r.height) / 2);
    return Path()
      ..moveTo(r.left + n, r.top)
      ..lineTo(r.right - n, r.top)
      ..lineTo(r.right - n, r.top + n)
      ..lineTo(r.right, r.top + n)
      ..lineTo(r.right, r.bottom - n)
      ..lineTo(r.right - n, r.bottom - n)
      ..lineTo(r.right - n, r.bottom)
      ..lineTo(r.left + n, r.bottom)
      ..lineTo(r.left + n, r.bottom - n)
      ..lineTo(r.left, r.bottom - n)
      ..lineTo(r.left, r.top + n)
      ..lineTo(r.left + n, r.top + n)
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    // Stroke inside the rect so the outline never leaks past the layout box.
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint()
      ..strokeJoin = StrokeJoin.miter
      ..isAntiAlias = false);
  }

  @override
  PixelNotchBorder copyWith({BorderSide? side, double? notch}) =>
      PixelNotchBorder(notch: notch ?? this.notch, side: side ?? this.side);

  @override
  ShapeBorder scale(double t) =>
      PixelNotchBorder(notch: notch * t, side: side.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is PixelNotchBorder) {
      return PixelNotchBorder(
          notch: _lerp(a.notch, notch, t), side: BorderSide.lerp(a.side, side, t));
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is PixelNotchBorder) {
      return PixelNotchBorder(
          notch: _lerp(notch, b.notch, t), side: BorderSide.lerp(side, b.side, t));
    }
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is PixelNotchBorder && other.notch == notch && other.side == side;

  @override
  int get hashCode => Object.hash(notch, side);
}

double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// A hard, blur-free shadow: the notched shape filled with [color], shifted
/// down by [offset] behind [child]. Adds [offset] to the layout height.
class HardShadow extends StatelessWidget {
  const HardShadow({
    super.key,
    required this.child,
    required this.color,
    this.offset = 3,
    this.notch = 2,
  });

  final Widget child;
  final Color color;
  final double offset;
  final double notch;

  @override
  Widget build(BuildContext context) {
    if (offset == 0) return child;
    return CustomPaint(
      painter: _ShadowPainter(color, offset, notch),
      child: Padding(
        padding: EdgeInsets.only(bottom: offset),
        child: child,
      ),
    );
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.color, this.offset, this.notch);
  final Color color;
  final double offset, notch;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, offset, size.width, size.height - offset);
    final path = PixelNotchBorder(notch: notch).getOuterPath(rect);
    canvas.drawPath(path, Paint()
      ..color = color
      ..isAntiAlias = false);
  }

  @override
  bool shouldRepaint(_ShadowPainter o) =>
      o.color != color || o.offset != offset || o.notch != notch;
}

/// A 12x12 on/off grid. '#' is on, anything else is off.
class PixelGlyph {
  const PixelGlyph(this.rows);
  final List<String> rows;
}

abstract final class PixelIcons {
  static const PixelGlyph home = PixelGlyph([
    '............',
    '.....##.....',
    '....#..#....',
    '...#....#...',
    '..#......#..',
    '.#........#.',
    '..#......#..',
    '..#..##..#..',
    '..#..##..#..',
    '..#..##..#..',
    '..########..',
    '............',
  ]);

  static const PixelGlyph entries = PixelGlyph([
    '............',
    '.##.#######.',
    '............',
    '............',
    '.##.#######.',
    '............',
    '............',
    '.##.#######.',
    '............',
    '............',
    '.##.#####...',
    '............',
  ]);

  static const PixelGlyph budgets = PixelGlyph([
    '............',
    '.#######....',
    '.#######....',
    '............',
    '.##########.',
    '.##########.',
    '............',
    '.####.......',
    '.####.......',
    '............',
    '.#.#.#.#.#..',
    '............',
  ]);

  static const PixelGlyph history = PixelGlyph([
    '....####....',
    '..##....##..',
    '.#....#...#.',
    '.#....#...#.',
    '#.....#....#',
    '#.....###..#',
    '#..........#',
    '.#........#.',
    '.#........#.',
    '..##....##..',
    '....####....',
    '............',
  ]);

  static const PixelGlyph settings = PixelGlyph([
    '............',
    '..##........',
    '############',
    '..##........',
    '............',
    '.......##...',
    '############',
    '.......##...',
    '............',
    '.....##.....',
    '############',
    '.....##.....',
  ]);

  static const PixelGlyph eye = PixelGlyph([
    '............',
    '............',
    '....####....',
    '..##....##..',
    '.#...##...#.',
    '#...####...#',
    '#...####...#',
    '.#...##...#.',
    '..##....##..',
    '....####....',
    '............',
    '............',
  ]);

  static const PixelGlyph eyeOff = PixelGlyph([
    '#...........',
    '.#..........',
    '..#.####....',
    '..##....##..',
    '.#..###...#.',
    '#...####...#',
    '#...#####..#',
    '.#...##.#.#.',
    '..##....###.',
    '....####..#.',
    '...........#',
    '............',
  ]);

  static const PixelGlyph plus = PixelGlyph([
    '............',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.##########.',
    '.##########.',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '............',
  ]);

  static const PixelGlyph close = PixelGlyph([
    '............',
    '.##......##.',
    '..##....##..',
    '...##..##...',
    '....####....',
    '.....##.....',
    '....####....',
    '...##..##...',
    '..##....##..',
    '.##......##.',
    '............',
    '............',
  ]);

  static const PixelGlyph chevronLeft = PixelGlyph([
    '............',
    '.......##...',
    '......##....',
    '.....##.....',
    '....##......',
    '...##.......',
    '...##.......',
    '....##......',
    '.....##.....',
    '......##....',
    '.......##...',
    '............',
  ]);

  static const PixelGlyph chevronRight = PixelGlyph([
    '............',
    '...##.......',
    '....##......',
    '.....##.....',
    '......##....',
    '.......##...',
    '.......##...',
    '......##....',
    '.....##.....',
    '....##......',
    '...##.......',
    '............',
  ]);

  static const PixelGlyph trash = PixelGlyph([
    '............',
    '...######...',
    '.##########.',
    '............',
    '..##....##..',
    '..##.##.##..',
    '..##.##.##..',
    '..##.##.##..',
    '..##.##.##..',
    '..########..',
    '............',
    '............',
  ]);

  static const PixelGlyph calendar = PixelGlyph([
    '............',
    '..##....##..',
    '.##########.',
    '.##########.',
    '.##......##.',
    '.##########.',
    '.##########.',
    '.##......##.',
    '.##..##..##.',
    '.##########.',
    '............',
    '............',
  ]);

  static const PixelGlyph edit = PixelGlyph([
    '..........##',
    '........####',
    '.......####.',
    '......####..',
    '.....####...',
    '....####....',
    '...####.....',
    '..####......',
    '.####.......',
    '.###........',
    '.##.........',
    '............',
  ]);

  /// A jar with a coin in it.
  static const PixelGlyph savings = PixelGlyph([
    '............',
    '...######...',
    '....####....',
    '..########..',
    '.#........#.',
    '.#...##...#.',
    '.#..#..#..#.',
    '.#...##...#.',
    '.#........#.',
    '.#........#.',
    '..########..',
    '............',
  ]);
}

class PixelIcon extends StatelessWidget {
  const PixelIcon(this.glyph,
      {super.key, this.size = 24, this.color, this.semanticLabel});

  final PixelGlyph glyph;
  final double size;
  final Color? color;
  final String? semanticLabel;

  /// Cell size snapped down to whole device pixels (at least one).
  static double snappedCell(double size, double dpr) {
    final cell = size / 12;
    return math.max(1, (cell * dpr).floorToDouble()) / dpr;
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final c = color ??
        IconTheme.of(context).color ??
        context.colors.ink;
    final icon = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlyphPainter(glyph, snappedCell(size, dpr), c),
      ),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: icon);
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.cell, this.color);
  final PixelGlyph glyph;
  final double cell;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = cell * 12;
    final dx = (size.width - w) / 2, dy = (size.height - w) / 2;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var y = 0; y < glyph.rows.length; y++) {
      final row = glyph.rows[y];
      for (var x = 0; x < row.length; x++) {
        if (row[x] == '#') {
          canvas.drawRect(
              Rect.fromLTWH(dx + x * cell, dy + y * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter o) =>
      o.glyph != glyph || o.cell != cell || o.color != color;
}

const _crystalRows = [
  '.......o.......',
  '......o#o......',
  '.....o###o.....',
  '....o#####o....',
  '...o#######o...',
  '..o#########o..',
  '..o#####.###o..',
  '..o####...##o..',
  '..o###.....#o..',
  '..o####...##o..',
  '..o#####.###o..',
  '..o#########o..',
  '...o#######o...',
  '....o#####o....',
  '.....o###o.....',
  '......o#o......',
  '.......o.......',
];

/// The 15x17 crystal sprite, with an optional one-shot accent glint.
class PixelCrystal extends StatefulWidget {
  const PixelCrystal({super.key, this.cell = 2, this.glint = false});

  final double cell;
  final bool glint;

  @override
  State<PixelCrystal> createState() => _PixelCrystalState();
}

class _PixelCrystalState extends State<PixelCrystal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  bool _played = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _ctl.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _maybePlay();
  }

  @override
  void didUpdateWidget(PixelCrystal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybePlay();
  }

  void _maybePlay() {
    if (widget.glint && !_played) {
      _played = true;
      _ctl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cell = widget.cell;
    final visible = _ctl.isAnimating;
    // 4 hard frames: 0 small plus, 1 large plus, 2 large plus, 3 small plus.
    final frame = math.min(3, (_ctl.value * 4).floor());
    final arm = (frame == 1 || frame == 2) ? 2 : 1;
    // Reduced motion: still sparkle fading out over the same 900ms.
    final opacity = _reduced ? 1 - _ctl.value : 1.0;
    return SizedBox(
      width: 15 * cell,
      height: 17 * cell,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _CrystalPainter(cell, c.lineStrong, c.ink2)),
          ),
          if (visible)
            Positioned.fill(
              key: const Key('crystal-glint'),
              child: Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: CustomPaint(
                  painter: _GlintPainter(cell, c.accent, _reduced ? 2 : arm),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CrystalPainter extends CustomPainter {
  _CrystalPainter(this.cell, this.rim, this.body);
  final double cell;
  final Color rim, body;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    for (var y = 0; y < _crystalRows.length; y++) {
      for (var x = 0; x < 15; x++) {
        final ch = _crystalRows[y][x];
        if (ch == '.') continue;
        p.color = ch == 'o' ? rim : body;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
      }
    }
  }

  @override
  bool shouldRepaint(_CrystalPainter o) =>
      o.cell != cell || o.rim != rim || o.body != body;
}

class _GlintPainter extends CustomPainter {
  _GlintPainter(this.cell, this.color, this.arm);
  final double cell;
  final Color color;
  final int arm;

  // Centre cell of the sparkle at the crystal's shoulder.
  static const _col = 10, _row = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..isAntiAlias = false;
    void dot(int dx, int dy) => canvas.drawRect(
        Rect.fromLTWH((_col + dx) * cell, (_row + dy) * cell, cell, cell), p);
    dot(0, 0);
    for (var i = 1; i <= arm; i++) {
      dot(i, 0);
      dot(-i, 0);
      dot(0, i);
      dot(0, -i);
    }
  }

  @override
  bool shouldRepaint(_GlintPainter o) =>
      o.cell != cell || o.color != color || o.arm != arm;
}

/// Quantises progress to 12 hard steps (clamped to 0..1).
double ditherStep(double t) => (t.clamp(0.0, 1.0) * 12).floor() / 12;

Color meterColor(LucentColors c, double percent) {
  if (percent > 100) return c.over;
  if (percent >= 80) return c.caution;
  return c.accent;
}

/// Pixel progress bar: solid fill, a checkerboard edge, a dotted empty track.
class DitherBar extends StatefulWidget {
  const DitherBar({super.key, required this.percent, this.height = 8, this.color});

  final double percent;
  final double height;

  /// Fill colour; defaults to [meterColor] for [percent].
  final Color? color;

  @override
  State<DitherBar> createState() => DitherBarState();
}

class DitherBarState extends State<DitherBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 480));
  double _from = 0, _to = 0;
  bool _started = false;

  double get _target => widget.percent.clamp(0, 100) / 100;

  /// Current fill fraction (0..1), already stepped.
  @visibleForTesting
  double get shown =>
      _from + (_to - _from) * ditherStep(_ctl.value);

  @override
  void initState() {
    super.initState();
    _ctl.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _to = _target;
    if (MediaQuery.disableAnimationsOf(context)) {
      _from = _to;
      _ctl.value = 1;
    } else {
      _from = 0;
      _ctl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(DitherBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.percent == widget.percent) return;
    final now = shown;
    _to = _target;
    if (MediaQuery.disableAnimationsOf(context)) {
      _from = _to;
      _ctl.value = 1;
    } else {
      _from = now;
      _ctl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: CustomPaint(
        painter: _DitherPainter(
          progress: shown,
          fill: widget.color ?? meterColor(c, widget.percent),
          track: c.ink3,
        ),
      ),
    );
  }
}

class _DitherPainter extends CustomPainter {
  _DitherPainter(
      {required this.progress, required this.fill, required this.track});
  final double progress;
  final Color fill, track;

  static const _cell = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final p = Paint()..isAntiAlias = false;
    final rows = (size.height / _cell).ceil();
    final cols = (size.width / _cell).ceil();
    final fillCols = (size.width * progress / _cell).floor();

    // Empty track: one 2x2 dot lit in every 4x4.
    p.color = track;
    for (var r = 0; r < rows; r += 2) {
      for (var c = 0; c < cols; c += 2) {
        if (c < fillCols) continue;
        canvas.drawRect(Rect.fromLTWH(c * _cell, r * _cell, _cell, _cell), p);
      }
    }
    if (fillCols <= 0) return;

    p.color = fill;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, math.min(size.width, fillCols * _cell), size.height),
        p);
    // 2-cell checkerboard edge past the fill (drawn over the track, which stays visible, as in the CSS).
    if (progress < 1) {
      for (var r = 0; r < rows; r++) {
        for (var k = 0; k < 2; k++) {
          final c = fillCols + k;
          if (c >= cols || (r + k) % 2 != 0) continue;
          canvas.drawRect(Rect.fromLTWH(c * _cell, r * _cell, _cell, _cell), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DitherPainter o) =>
      o.progress != progress || o.fill != fill || o.track != track;
}

/// A checkerboard block standing in for a hidden amount.
class PixelMask extends StatefulWidget {
  const PixelMask({super.key, this.chars = 5, required this.style});

  final int chars;
  final TextStyle style;

  /// A checker cell (c + r even) is lit at [step] (1..4) when its rank
  /// ((c + r) ~/ 2) % 4 is below the step, giving four distinct frames.
  static bool _isLit(int c, int r, int step) =>
      (r + c) % 2 == 0 && (((c + r) ~/ 2) % 4) < step;

  /// Number of cells drawn at [step] on a [cols] x [rows] cell grid.
  @visibleForTesting
  static int litCellsAtStep(int cols, int rows, int step) {
    var n = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (_isLit(c, r, step)) n++;
      }
    }
    return n;
  }

  @override
  State<PixelMask> createState() => _PixelMaskState();
}

class _PixelMaskState extends State<PixelMask>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 160));
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctl.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctl.value = 1;
    } else {
      _ctl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final tp = TextPainter(
        text: TextSpan(text: '0', style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    final size = Size(widget.chars * tp.width,
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) * 0.72);
    tp.dispose();
    final step = (_ctl.value * 4).floor();
    return SizedBox.fromSize(
      size: size,
      child: CustomPaint(
        painter: _MaskPainter(context.colors.ink2, step),
      ),
    );
  }
}

class _MaskPainter extends CustomPainter {
  _MaskPainter(this.color, this.step);
  final Color color;
  final int step; // 0..4 of 4 dissolve steps

  static const _cell = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (step <= 0) return;
    canvas.clipRect(Offset.zero & size);
    final p = Paint()
      ..color = color
      ..isAntiAlias = false;
    // Ordered dissolve: each step lights a quarter of the lit checker cells.
    for (var r = 0; r * _cell < size.height; r++) {
      for (var c = 0; c * _cell < size.width; c++) {
        if (!PixelMask._isLit(c, r, step)) continue;
        canvas.drawRect(Rect.fromLTWH(c * _cell, r * _cell, _cell, _cell), p);
      }
    }
  }

  @override
  bool shouldRepaint(_MaskPainter o) => o.color != color || o.step != step;
}
