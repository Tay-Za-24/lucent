import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/goal.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../money.dart';
import '../theme.dart';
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

/// Amount with the currency symbol rendered at ~60% size in the secondary color.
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
          TextSpan(text: hidden ? hiddenAmount : formatNumber(minor, s.decimals)),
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
      child: Text(DateFormat('MMMM yyyy').format(m), style: context.text.item),
    );
  }
}

/// 4pt flat progress bar: accent, caution at >=80%, "over" above 100%.
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.spent, required this.limit});
  final int spent;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ratio = limit <= 0 ? (spent > 0 ? 1.0 : 0.0) : spent / limit;
    final color = ratio > 1 ? c.over : (ratio >= 0.8 ? c.caution : c.accent);
    final reduce = MediaQuery.of(context).disableAnimations;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 4,
        child: ColoredBox(
          color: c.line,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
            duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            builder: (_, v, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: ColoredBox(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// One budget: name and "spent of limit" on the left; "left / over" on the
/// right with a thin progress bar directly below it (unless [showBar] is off).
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
    if (limit == null) {
      status = Text('No limit', style: t.caption);
    } else {
      final over = line.left < 0;
      final label = over ? 'Over by ${fmt(-line.left)}' : '${fmt(line.left)} left';
      final style = over ? t.bodyAmount.copyWith(color: c.over) : t.bodyAmount;
      // The bar is exactly as wide as the "left" text above it.
      final width = (TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout()).width;
      status = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(label, style: style, maxLines: 1),
          if (showBar) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: width,
              child: BudgetBar(spent: line.spent, limit: limit),
            ),
          ],
        ],
      );
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 7), child: CategoryDot(line.category)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line.category.name, style: t.body),
                  if (caption != null) ...[
                    const SizedBox(height: 2),
                    Text(caption, style: t.caption),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 16),
            status,
          ],
        ),
      ),
    );
  }
}

class CategoryDot extends StatelessWidget {
  const CategoryDot(this.category, {super.key, this.size = 10});
  final Category? category;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: category == null
          ? context.colors.ink3
          : context.colors.category(category!.color),
      shape: BoxShape.circle,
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

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 8, 8),
    child: Row(
      children: [
        Expanded(child: Text(text, style: context.text.title)),
        ?trailing,
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: context.text.body.copyWith(color: context.colors.ink2),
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

/// Saved this month (income minus expenses) against the savings goal:
/// title and "saved of target" on the left, what's left to go on the right,
/// and a thin accent bar underneath.
class GoalRow extends StatelessWidget {
  const GoalRow({super.key, required this.progress, this.onTap});
  final GoalProgress progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final c = context.colors;
    final t = context.text;
    final p = progress;
    String fmt(int v) => shownMoney(s, v);
    final caption = p.needsIncome
        ? '${goalLabel(s, p.goal)} \u00b7 add income to work it out'
        : '${fmt(p.saved)} of ${fmt(p.target)} saved'
              '${p.goal.kind == GoalKind.percent ? ' \u00b7 ${shownPercent(s, p.goal.value)} of income' : ''}';
    final String status;
    final TextStyle statusStyle;
    if (p.needsIncome) {
      status = 'No income yet';
      statusStyle = t.caption;
    } else if (p.reached) {
      status = 'Goal reached';
      statusStyle = t.bodyAmount.copyWith(color: c.accent);
    } else {
      status = '${fmt(p.toGo)} to go';
      statusStyle = t.bodyAmount;
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Saved', style: t.body),
                      const SizedBox(height: 2),
                      Text(caption, style: t.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Text(status, style: statusStyle, maxLines: 1),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                child: ColoredBox(
                  color: c.line,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: p.fraction,
                    child: ColoredBox(color: c.accent),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Text where each run of [hiddenAmount] (or the percent mask) renders as a
/// [PixelMask]. Screen readers hear "Amount hidden" for each run.
class MaskedText extends StatelessWidget {
  const MaskedText(this.text,
      {super.key, required this.style, this.textAlign, this.maxLines});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;

  static final _sentinel = RegExp('$hiddenAmount|\u2022\u2022%');

  @override
  Widget build(BuildContext context) {
    final matches = _sentinel.allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(text, style: style, textAlign: textAlign, maxLines: maxLines);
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
      semanticsLabel: text.replaceAll(_sentinel, 'Amount hidden'),
    );
  }
}
