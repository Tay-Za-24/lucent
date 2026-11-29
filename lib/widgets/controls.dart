import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'common.dart' show MaskedText;
import 'pixel.dart';

// ---------------------------------------------------------------- Haptics

enum Haptic { none, light, selection, medium, heavy }

Future<void> fireHaptic(Haptic h) {
  switch (h) {
    case Haptic.none:
      return Future.value();
    case Haptic.light:
      return HapticFeedback.lightImpact();
    case Haptic.selection:
      return HapticFeedback.selectionClick();
    case Haptic.medium:
      return HapticFeedback.mediumImpact();
    case Haptic.heavy:
      return HapticFeedback.heavyImpact();
  }
}

// ---------------------------------------------------------------- Keycaps

enum KeycapKind { primary, neutral, ghost }

class Keycap extends StatefulWidget {
  const Keycap({
    super.key,
    required this.onPressed,
    required this.child,
    this.kind = KeycapKind.neutral,
    this.haptic = Haptic.light,
    this.tooltip,
    this.semanticLabel,
    this.selected = false,
    this.notch = 2,
    this.depth = 3,
    this.minSize = const Size(44, 44),
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final KeycapKind kind;
  final Haptic haptic;
  final String? tooltip;
  final String? semanticLabel;

  /// A chosen neutral cap: accentSoft face with a 2px accent side.
  final bool selected;
  final double notch;
  final double depth;
  final Size minSize;
  final EdgeInsetsGeometry padding;

  @override
  State<Keycap> createState() => _KeycapState();
}

class _KeycapState extends State<Keycap> {
  bool _down = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void didUpdateWidget(Keycap old) {
    super.didUpdateWidget(old);
    if (widget.onPressed == null) _down = false;
  }

  void _setDown(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = context.text;
    final ghost = widget.kind == KeycapKind.ghost;
    final Color fill, content, shadow;
    BorderSide side = BorderSide.none;
    if (!_enabled) {
      fill = ghost ? Colors.transparent : c.surface;
      content = c.ink3;
      shadow = Colors.transparent;
      if (!ghost) side = BorderSide(color: c.line);
    } else {
      switch (widget.kind) {
        case KeycapKind.primary:
          fill = c.accent;
          content = c.onAccent;
          shadow = c.accentKeycap;
        case KeycapKind.neutral:
          fill = widget.selected ? c.accentSoft : c.raised;
          content = c.ink;
          shadow = c.keycap;
          side = widget.selected
              ? BorderSide(color: c.accent, width: 2)
              : BorderSide(color: c.lineStrong);
        case KeycapKind.ghost:
          fill = _down ? c.accentSoft : Colors.transparent;
          content = c.accent;
          shadow = Colors.transparent;
      }
    }

    final shape = PixelNotchBorder(notch: widget.notch, side: side);
    Widget face = DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: shape),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minSize.width,
          minHeight: widget.minSize.height,
        ),
        child: Padding(
          padding: widget.padding,
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DefaultTextStyle.merge(
              style: text.button.copyWith(color: content),
              child: IconTheme.merge(
                data: IconThemeData(color: content),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );

    if (_focused) {
      face = Stack(
        clipBehavior: Clip.none,
        children: [
          face,
          Positioned(
            left: -4,
            top: -4,
            right: -4,
            bottom: -4,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: PixelNotchBorder(
                    notch: widget.notch + 2,
                    side: BorderSide(color: c.accent, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Ghost caps have no shadow and do not drop. The others reserve `depth`
    // below the face; pressing moves the face into it.
    if (!ghost) {
      face = (_down && _enabled)
          ? Padding(
              padding: EdgeInsets.only(top: widget.depth),
              child: face,
            )
          : HardShadow(
              color: shadow,
              offset: widget.depth,
              notch: widget.notch,
              child: face,
            );
    }

    Widget result = FocusableActionDetector(
      enabled: _enabled,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled
            ? (_) {
                _setDown(true);
                fireHaptic(widget.haptic);
              }
            : null,
        onTapUp: _enabled ? (_) => _setDown(false) : null,
        onTapCancel: _enabled ? () => _setDown(false) : null,
        onTap: widget.onPressed,
        child: face,
      ),
    );

    result = Semantics(
      button: true,
      enabled: _enabled,
      selected: widget.selected ? true : null,
      label: widget.semanticLabel,
      container: true,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onPressed,
      child: result,
    );
    if (widget.tooltip != null) {
      result = Tooltip(
        message: widget.tooltip!,
        excludeFromSemantics: true,
        child: result,
      );
    }
    return result;
  }
}

class LucentButton extends StatelessWidget {
  const LucentButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = KeycapKind.neutral,
    this.haptic = Haptic.light,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final KeycapKind kind;
  final Haptic haptic;
  final PixelGlyph? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final text = Builder(
      builder: (context) => MaskedText(
        label,
        style: DefaultTextStyle.of(context).style,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final cap = Keycap(
      onPressed: onPressed,
      kind: kind,
      haptic: haptic,
      padding: EdgeInsets.symmetric(
        horizontal: kind == KeycapKind.ghost ? Space.s3 : Space.s4,
        vertical: Space.s3,
      ),
      child: icon == null
          ? text
          // Flexible needs a bounded width; in a Row or horizontal list the
          // label simply takes its natural width.
          : LayoutBuilder(
              builder: (context, c) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PixelIcon(icon!, size: 16),
                  const SizedBox(width: Space.s2),
                  c.hasBoundedWidth ? Flexible(child: text) : text,
                ],
              ),
            ),
    );
    return expand ? SizedBox(width: double.infinity, child: cap) : cap;
  }
}

class IconKeycap extends StatelessWidget {
  const IconKeycap(
    this.glyph, {
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.kind = KeycapKind.ghost,
    this.haptic = Haptic.light,
  });

  final PixelGlyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final KeycapKind kind;
  final Haptic haptic;

  @override
  Widget build(BuildContext context) => Keycap(
    onPressed: onPressed,
    kind: kind,
    haptic: haptic,
    tooltip: tooltip,
    semanticLabel: tooltip,
    padding: EdgeInsets.zero,
    minSize: const Size(44, 44),
    child: PixelIcon(glyph, size: 24),
  );
}

class AddKeycap extends StatelessWidget {
  const AddKeycap({super.key, required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Keycap(
    onPressed: onPressed,
    kind: KeycapKind.primary,
    tooltip: tooltip,
    semanticLabel: tooltip,
    notch: 4,
    depth: 6,
    padding: EdgeInsets.zero,
    minSize: const Size(56, 56),
    child: const PixelIcon(PixelIcons.plus, size: 24),
  );
}

// ---------------------------------------------------------------- Label

/// The `label` role: shown uppercase, but screen readers get [text] as
/// written (sentence case), so it is not spelled out letter by letter.
class LabelText extends StatelessWidget {
  const LabelText(
    this.text, {
    super.key,
    this.style,
    this.color,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final String text;
  final TextStyle? style;
  final Color? color;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    var st = context.text.label;
    if (style != null) st = st.merge(style);
    if (color != null) st = st.copyWith(color: color);
    return Text(
      text.toUpperCase(),
      semanticsLabel: text,
      style: st,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
    );
  }
}

// ---------------------------------------------------------------- Tag

enum TagKind { usual, month, archived }

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.kind = TagKind.usual});

  final String text;
  final TagKind kind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Color fg, edge, fill;
    switch (kind) {
      case TagKind.usual:
        fg = c.ink2;
        edge = c.lineStrong;
        fill = Colors.transparent;
      case TagKind.month:
        fg = c.accent;
        edge = c.accent;
        fill = c.accentSoft;
      case TagKind.archived:
        fg = c.ink3;
        edge = c.line;
        fill = Colors.transparent;
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: PixelNotchBorder(notch: 1, side: BorderSide(color: edge)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: LabelText(text, color: fg),
      ),
    );
  }
}

// ---------------------------------------------------------------- Field

class LucentField extends StatefulWidget {
  const LucentField({
    super.key,
    this.fieldKey,
    this.label,
    this.controller,
    this.helper,
    this.error,
    this.prefix,
    this.suffix,
    this.textColor,
    this.hint,
    this.autofocus = false,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
    this.money = false,
    this.large = false,
    this.maxLines = 1,
    this.focusNode,
  });

  final Key? fieldKey;
  final String? label;
  final TextEditingController? controller;
  final String? helper;
  final String? error;
  final String? prefix;
  final String? suffix;
  final Color? textColor;
  final String? hint;
  final bool autofocus;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool money;

  /// The amount being typed: display size, symbol in ink2 at 60%.
  final bool large;
  final int maxLines;
  final FocusNode? focusNode;

  @override
  State<LucentField> createState() => _LucentFieldState();
}

class _LucentFieldState extends State<LucentField> {
  FocusNode? _own;
  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(LucentField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _own)?.removeListener(_onFocus);
      _node.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _own?.dispose();
    super.dispose();
  }

  void _onFocus() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = context.text;
    final hasError = widget.error != null;
    final BorderSide side = hasError
        ? BorderSide(color: c.over, width: 2)
        : _node.hasFocus
        ? BorderSide(color: c.accent, width: 2)
        : BorderSide(color: c.lineStrong);
    var style = widget.large
        ? text.displayAmount
        : widget.money
        ? text.bodyAmount
        : text.item;
    if (widget.textColor != null) style = style.copyWith(color: widget.textColor);
    final below = widget.error ?? widget.helper;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          ExcludeSemantics(
            child: LabelText(widget.label!),
          ),
          const SizedBox(height: Space.s2),
        ],
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _node.requestFocus(),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: c.surface,
              shape: PixelNotchBorder(notch: 2, side: side),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s3,
                  vertical: Space.s3,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.prefix != null) ...[
                      Text(
                        widget.prefix!,
                        style: widget.large
                            ? style.copyWith(
                                fontSize: (style.fontSize ?? 16) * 0.6,
                                color: c.ink2,
                                letterSpacing: 0,
                              )
                            : style.copyWith(color: c.ink2),
                      ),
                      SizedBox(width: widget.large ? Space.s1 : Space.s2),
                    ],
                    Expanded(
                      child: Semantics(
                        label: widget.label,
                        child: TextField(
                          key: widget.fieldKey,
                          controller: widget.controller,
                          focusNode: _node,
                          autofocus: widget.autofocus,
                          keyboardType: widget.keyboardType,
                          inputFormatters: widget.inputFormatters,
                          textCapitalization: widget.textCapitalization,
                          onChanged: widget.onChanged,
                          onSubmitted: widget.onSubmitted,
                          maxLines: widget.maxLines,
                          style: style,
                          cursorColor: c.accent,
                          // Only the LucentField box draws; the theme's input
                          // borders must not show through.
                          decoration: InputDecoration(
                            isCollapsed: true,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            hintText: widget.hint,
                            hintStyle: style.copyWith(color: c.ink3),
                          ),
                        ),
                      ),
                    ),
                    if (widget.suffix != null) ...[
                      const SizedBox(width: Space.s2),
                      Text(
                        widget.suffix!,
                        style: style.copyWith(color: c.ink2),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (below != null) ...[
          const SizedBox(height: Space.s2),
          Text(
            below,
            style: text.caption.copyWith(color: hasError ? c.over : c.ink2),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- Choice

class ChoiceOption<T> {
  const ChoiceOption(this.value, {required this.label, this.detail, this.key});
  final T value;
  final String label;
  final String? detail;
  final Key? key;
}

class ChoiceSegments<T> extends StatelessWidget {
  const ChoiceSegments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<ChoiceOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = context.text;
    final children = <Widget>[];
    for (var i = 0; i < options.length; i++) {
      final o = options[i];
      final selected = o.value == value;
      final fg = selected ? c.accent : c.ink2;
      final face = DecoratedBox(
        decoration: ShapeDecoration(
          color: selected ? c.accentSoft : c.raised,
          shape: PixelNotchBorder(
            notch: 1,
            side: selected
                ? BorderSide(color: c.accent, width: 2)
                : BorderSide(color: c.lineStrong),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s3,
              vertical: Space.s2,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o.detail == null)
                    Text(o.label, style: text.button.copyWith(color: fg))
                  else ...[
                    LabelText(o.label, color: fg),
                    Text(o.detail!, style: text.item.copyWith(color: fg)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
      children.add(
        Expanded(
          child: Semantics(
            selected: selected,
            button: true,
            child: GestureDetector(
              key: o.key,
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (selected) return;
                fireHaptic(Haptic.selection);
                onChanged(o.value);
              },
              child: selected
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: face,
                    )
                  : HardShadow(color: c.keycap, notch: 1, child: face),
            ),
          ),
        ),
      );
      if (i < options.length - 1) children.add(const SizedBox(width: Space.s2));
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

// ---------------------------------------------------------------- Tree

class TreeItem {
  const TreeItem(this.text, {this.trailing, this.color});
  final String text;
  final Widget? trailing;
  final Color? color;
}

class TreeList extends StatelessWidget {
  const TreeList({super.key, required this.items});

  final List<TreeItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.text.item.copyWith(
      fontSize: 14,
      height: 20 / 14,
      color: c.ink2,
    );
    return Padding(
      padding: const EdgeInsets.only(left: Space.s1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 28),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 12,
                      child: CustomPaint(
                        painter: _TwigPainter(
                          last: i == items.length - 1,
                          color: c.lineStrong,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s2),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.s1),
                        child: Text(
                          items[i].text,
                          style: style.copyWith(color: items[i].color),
                        ),
                      ),
                    ),
                    if (items[i].trailing != null) ...[
                      const SizedBox(width: Space.s2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: DefaultTextStyle.merge(
                          style: style.copyWith(color: items[i].color),
                          child: items[i].trailing!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TwigPainter extends CustomPainter {
  _TwigPainter({required this.last, required this.color});
  final bool last;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..isAntiAlias = false;
    // Stem runs the full row, or stops at the branch on the last one.
    canvas.drawRect(Rect.fromLTWH(2, 0, 2, last ? 15 : size.height), p);
    canvas.drawRect(const Rect.fromLTWH(2, 13, 10, 2), p);
  }

  @override
  bool shouldRepaint(_TwigPainter o) => o.last != last || o.color != color;
}

// ---------------------------------------------------------------- Dialog

Future<T?> showLucentDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  barrierColor: Colors.black54,
  builder: builder,
);

class LucentDialog extends StatelessWidget {
  const LucentDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.leading,
  });

  final String title;
  final Widget content;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: Space.s4,
        vertical: Space.s5,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: HardShadow(
          offset: 6,
          notch: 4,
          color: c.keycap,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: c.surface,
              shape: PixelNotchBorder(
                notch: 4,
                side: BorderSide(color: c.line),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    container: true,
                    namesRoute: true,
                    header: true,
                    child: Text(title, style: context.text.title),
                  ),
                  const SizedBox(height: Space.s5),
                  Flexible(child: SingleChildScrollView(child: content)),
                  const SizedBox(height: Space.s5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (leading != null) Flexible(child: leading!),
                      Expanded(
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: Space.s2,
                          runSpacing: Space.s2,
                          children: actions,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Tab bar

class PixelTab {
  const PixelTab(this.glyph, this.label);
  final PixelGlyph glyph;
  final String label;
}

class PixelTabBar extends StatelessWidget {
  const PixelTabBar({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  final List<PixelTab> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Fixed-height bar: let labels grow with text size, but only so far.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    label: tabs[i].label,
                    excludeSemantics: true,
                    onTap: () => _select(i),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _select(i),
                      child: _TabItem(
                        tab: tabs[i],
                        current: i == index,
                        scaler: scaler,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _select(int i) {
    if (i == index) return;
    fireHaptic(Haptic.selection);
    onChanged(i);
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.current,
    required this.scaler,
  });

  final PixelTab tab;
  final bool current;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = current ? c.accent : c.ink2;
    return Stack(
      children: [
        if (current)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: FractionallySizedBox(
              widthFactor: 0.4,
              child: Container(height: 2, color: c.accent),
            ),
          ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelIcon(tab.glyph, size: 24, color: color),
              const SizedBox(height: Space.s1),
              Text(
                tab.label.toUpperCase(),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textScaler: scaler,
                style: context.text.label.copyWith(color: color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
