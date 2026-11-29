import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/goal.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../money.dart';
import '../theme.dart';
import 'controls.dart';
import 'pixel.dart';

/// Gives every widget below it access to the [AppStore] and rebuilds
/// dependents when the store changes.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Access without subscribing to changes (for callbacks).
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

/// What an amount shows as while amounts are hidden.
const hiddenAmount = '\u2022\u2022\u2022\u2022\u2022';

/// [formatMoney], or a mask when the store hides amounts.
String shownMoney(AppStore s, int minor, {bool plus = false}) {
  if (!s.hideAmounts) return formatMoney(minor, s.currency, s.decimals, plus: plus);
  return s.currency.isEmpty ? hiddenAmount : '${s.currency} $hiddenAmount';
}

/// A percentage of income, or a mask when the store hides amounts.
String shownPercent(AppStore s, int percent) =>
    s.hideAmounts ? '\u2022\u2022%' : '$percent%';

/// Amount with the currency symbol rendered at ~60% size in the secondary
/// color. While amounts are hidden the digits are a [PixelMask].
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.minor, {
    super.key,
    required this.style,
    this.plus = false,
    this.color,
    this.textAlign,
  });

  final int minor;
  final TextStyle style;
  final bool plus;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final c = context.colors;
    final base = style.copyWith(color: color ?? style.color);
    final big = (style.fontSize ?? 16) >= 28;
    final hidden = s.hideAmounts;
    final sign = hidden ? '' : (minor < 0 ? minus : (plus ? '+' : ''));
    final sym = s.currency;
    return Text.rich(
      TextSpan(
        children: [
          if (sign.isNotEmpty) TextSpan(text: sign),
          if (sym.isNotEmpty)
            TextSpan(
              text: '$sym${big ? '\u2009' : ' '}',
              style: big
                  ? base.copyWith(
                      fontSize: (style.fontSize ?? 16) * 0.6,
                      color: color ?? c.ink2,
                      letterSpacing: 0,
                    )
                  : null,
            ),
          if (hidden)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: PixelMask(chars: 5, style: base),
            )
          else
            TextSpan(text: formatNumber(minor, s.decimals)),
        ],
      ),
      style: base,
      textAlign: textAlign,
      maxLines: 1,
      softWrap: false,
      semanticsLabel: hidden ? 'Amount hidden' : formatMoney(minor, sym, s.decimals, plus: plus),
    );
  }
}

/// Static month title, e.g. "September 2026".
class MonthTitle extends StatelessWidget {
  const MonthTitle({super.key, this.month});

  /// Defaults to the store's current month.
  final DateTime? month;

  @override
  Widget build(BuildContext context) {
    final m = month ?? StoreScope.of(context).month;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        DateFormat('MMMM yyyy').format(m),
        style: context.text.title.copyWith(color: context.colors.ink),
      ),
    );
  }
}

/// One budget: name and "spent of limit" on the left, what's left on the
/// right, and (unless [showBar] is off) a dither bar with its percent
/// underneath, running from the name to the edge.
class BudgetRow extends StatelessWidget {
  const BudgetRow({super.key, required this.line, this.onTap, this.showBar = true});
  final BudgetLine line;
  final VoidCallback? onTap;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final c = context.colors;
    final t = context.text;
    final limit = line.limit;
    String fmt(int v) => shownMoney(s, v);
    final String? caption = limit != null
        ? '${fmt(line.spent)} of ${fmt(limit)} spent'
        : (line.spent > 0 ? '${fmt(line.spent)} spent' : null);
    final Widget status;
    double? pct;
    if (limit == null) {
      status = const LabelText('No limit');
    } else {
      // A zero limit with spend has no real percentage: full bar, no figure.
      pct = limit <= 0 ? (line.spent > 0 ? 101.0 : 0.0) : line.spent * 100 / limit;
      final over = line.left < 0;
      final label = over ? 'Over by ${fmt(-line.left)}' : '${fmt(line.left)} left';
      final color = pct > 100 ? c.over : (pct >= 80 ? c.caution : c.ink);
      status = MaskedText(
        label,
        style: t.bodyAmount.copyWith(color: color),
        maxLines: 1,
      );
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 6), child: CategoryDot(line.category)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.category.name, style: t.item),
                      if (caption != null) ...[
                        const SizedBox(height: 2),
                        MaskedText(caption, style: t.caption),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Flexible(child: Align(alignment: Alignment.topRight, child: status)),
              ],
            ),
            if (showBar && pct != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: _MeterRow(percent: pct, height: 8, showPercent: limit! > 0),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A [DitherBar] with its rounded percent beside it, in the bar's colour.
class _MeterRow extends StatelessWidget {
  const _MeterRow({
    required this.percent,
    required this.height,
    this.color,
    this.showPercent = true,
  });
  final double percent;
  final double height;

  /// Overrides [meterColor] for the bar and the percent.
  final Color? color;
  final bool showPercent;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final c = context.colors;
    return Row(
      children: [
        Expanded(child: DitherBar(percent: percent, height: height, color: color)),
        if (showPercent) ...[
          const SizedBox(width: 8),
          MaskedText(
            shownPercent(s, percent.round()),
            style: context.text.label.copyWith(color: color ?? meterColor(c, percent)),
            maxLines: 1,
          ),
        ],
      ],
    );
  }
}

/// Square pixel swatch in the category's colour.
class CategoryDot extends StatelessWidget {
  const CategoryDot(this.category, {super.key, this.size = 8});
  final Category? category;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: ColoredBox(
      color: category == null
          ? context.colors.ink3
          : context.colors.category(category!.color),
    ),
  );
}

/// Hairline divider inset 16 from the leading edge.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.indent = 16});
  final double indent;
  @override
  Widget build(BuildContext context) => Divider(indent: indent, height: 1);
}

/// Uppercase `label` heading with an optional trailing widget.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 32, 16, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: LabelText(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Flexible(child: trailing!),
        ],
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.crystal = false});
  final String message;
  final bool crystal;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (crystal) ...[
          const PixelCrystal(cell: 2),
          const SizedBox(height: Space.s3),
        ],
        Text(
          message,
          textAlign: TextAlign.center,
          style: context.text.body.copyWith(color: context.colors.ink2),
        ),
      ],
    ),
  );
}

/// Centers content at max 720 wide on large screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
  );
}

/// Short description of a goal, e.g. "K 200,000 a month" or "20% of income".
String goalLabel(AppStore s, SavingsGoal g) => g.kind == GoalKind.amount
    ? '${shownMoney(s, g.value)} a month'
    : '${shownPercent(s, g.value)} of income';

/// Saved this month (income minus expenses) against the savings goal: a thick
/// dither bar with its percent, then the "saved of target" caption and what's
/// left to go. With [celebrate] on, the first time a month's goal is reached
/// in a run the crystal glints once and the phone taps.
class GoalRow extends StatelessWidget {
  const GoalRow({super.key, required this.progress, this.onTap, this.celebrate = false});
  final GoalProgress progress;
  final VoidCallback? onTap;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final p = progress;
    String fmt(int v) => shownMoney(s, v);
    final caption = p.needsIncome
        ? '${goalLabel(s, p.goal)} \u00b7 add income to work it out'
        : '${fmt(p.saved)} of ${fmt(p.target)} saved'
              '${p.goal.kind == GoalKind.percent ? ' \u00b7 ${shownPercent(s, p.goal.value)} of income' : ''}';
    final Widget status;
    if (p.needsIncome) {
      status = Text('No income yet', style: t.caption);
    } else if (p.reached) {
      status = _GoalReached(celebrate: celebrate);
    } else {
      status = MaskedText(
        '${fmt(p.toGo)} to go',
        style: t.bodyAmount,
        maxLines: 1,
      );
    }
    final percent = p.needsIncome ? 0.0 : (p.fraction * 100).clamp(0.0, 100.0);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _MeterRow(percent: percent, height: 12, color: context.colors.accent),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: MaskedText(caption, style: t.caption)),
                const SizedBox(width: 16),
                Flexible(child: status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Goal reached" beside the crystal. When [celebrate] is on and this month
/// hasn't glinted yet this run, the crystal glints once and taps the phone.
class _GoalReached extends StatefulWidget {
  const _GoalReached({required this.celebrate});
  final bool celebrate;
  @override
  State<_GoalReached> createState() => _GoalReachedState();
}

class _GoalReachedState extends State<_GoalReached> {
  bool _glint = false;
  DateTime? _glintMonth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeGlint();
  }

  @override
  void didUpdateWidget(_GoalReached old) {
    super.didUpdateWidget(old);
    _maybeGlint();
  }

  /// Glints once per month per run, but only while Home is actually on
  /// screen: celebrating, and not covered by another route (entry form).
  void _maybeGlint() {
    if (!widget.celebrate) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final s = StoreScope.read(context);
    if (s.glintedMonth == s.month) return;
    s.glintedMonth = s.month;
    _glint = true;
    _glintMonth = s.month;
    WidgetsBinding.instance.addPostFrameCallback((_) => fireHaptic(Haptic.medium));
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      PixelCrystal(key: ValueKey(_glintMonth), cell: 2, glint: _glint),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          'Goal reached',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.bodyAmount.copyWith(color: context.colors.accent),
        ),
      ),
    ],
  );
}

final _maskSentinel = RegExp('$hiddenAmount|\u2022\u2022%');

/// [s] as a screen reader should hear it: each hidden amount or percent
/// becomes "Amount hidden".
String spokenMasked(String s) => s.replaceAll(_maskSentinel, 'Amount hidden');

/// Text where each run of [hiddenAmount] (or the percent mask) renders as a
/// [PixelMask]. Screen readers hear "Amount hidden" for each run.
class MaskedText extends StatelessWidget {
  const MaskedText(this.text,
      {super.key,
      required this.style,
      this.textAlign,
      this.maxLines,
      this.overflow});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final matches = _maskSentinel.allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(text,
          style: style,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow);
    }
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in matches) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: PixelMask(chars: m.group(0) == hiddenAmount ? 5 : 2, style: style),
      ));
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      semanticsLabel: spokenMasked(text),
    );
  }
}
