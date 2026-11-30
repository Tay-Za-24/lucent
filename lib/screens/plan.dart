import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/plan.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'amount_editor.dart';

/// Keeps [month] within this month and 12 months ahead.
DateTime clampPlanMonth(DateTime month, DateTime current) {
  final last = DateTime(current.year, current.month + 12);
  if (month.isBefore(current)) return current;
  if (month.isAfter(last)) return last;
  return month;
}

/// Plan ahead: planned amounts per category for upcoming months, with the
/// month's totals set against the savings goal.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DateTime? _month;
  MonthPlan? _plan;
  int _loads = 0;

  DateTime _addMonths(DateTime m, int n) => DateTime(m.year, m.month + n);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs on first build and whenever the store notifies.
    final cur = StoreScope.read(context).currentMonth;
    _month = clampPlanMonth(_month ?? _addMonths(cur, 1), cur);
    _load();
  }

  Future<void> _load() async {
    final s = StoreScope.read(context);
    final m = _month!;
    final n = ++_loads;
    final p = await s.monthPlan(m);
    if (!mounted || n != _loads) return;
    setState(() => _plan = p);
  }

  void _go(int delta) {
    setState(() {
      _month = _addMonths(_month!, delta);
      _plan = null;
    });
    _load();
  }

  Future<void> _edit(PlanRow r) async {
    await showAmountEditor(
      context,
      category: r.category,
      month: _month!,
      amount: r.amount,
      own: r.own,
      // Open on the row's current choice, so switching it is a change.
      defaultUsual: !r.own && r.amount != null,
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final cur = s.currentMonth;
    final month = _month!;
    final plan = _plan;
    String fmt(int v) => shownMoney(s, v);

    Widget tree(PlanRow r) {
      final amount = r.amount;
      final used = r.parts.fold<int>(0, (sum, p) => sum + p.amount);
      final rest = amount == null ? 0 : amount - used;
      TextStyle small(Color color) =>
          t.item.copyWith(fontSize: 14, height: 20 / 14, color: color);
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 16, 12),
        child: TreeList(
          items: [
            for (final p in r.parts)
              TreeItem(
                p.name,
                trailing: MaskedText(fmt(p.amount), style: small(c.ink2)),
              ),
            if (rest > 0)
              TreeItem(
                'not split yet',
                color: c.ink3,
                trailing: MaskedText(fmt(rest), style: small(c.ink3)),
              ),
            if (rest < 0)
              TreeItem(
                'over by',
                color: c.over,
                trailing: MaskedText(fmt(-rest), style: small(c.over)),
              ),
          ],
        ),
      );
    }

    Widget row(PlanRow r) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _edit(r),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: CategoryDot(r.category),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(r.category.name, style: t.item)),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    r.amount == null
                        ? Text('—', style: t.bodyAmount)
                        : MoneyText(r.amount!, style: t.bodyAmount),
                    if (r.amount != null || r.own) ...[
                      const SizedBox(height: 4),
                      r.own
                          ? const Tag('This month', kind: TagKind.month)
                          : const Tag('Usual'),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        if (r.parts.isNotEmpty) tree(r),
      ],
    );

    Widget section(String title, List<PlanRow> rows, String empty, [Widget? extra]) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        if (rows.isEmpty && extra == null)
          EmptyState(empty)
        else ...[
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Hairline(indent: 0),
            row(rows[i]),
          ],
          if (extra != null) ...[
            if (rows.isNotEmpty) const Hairline(indent: 0),
            extra,
          ],
        ],
      ],
    );

    // Not a category: the month before's leftover, set to carry over.
    Widget? carried(MonthPlan p) {
      final amount = p.carriedIn;
      if (amount == null || p.carriedFrom == null) return null;
      return Padding(
        key: const Key('plan-carried-in'),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: PixelIcon(PixelIcons.savings, size: 12, color: c.ink3),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Carried over from ${DateFormat('MMMM').format(p.carriedFrom!)}',
                style: t.item,
              ),
            ),
            const SizedBox(width: 12),
            MaskedText(
              '${p.carriedFinal ? '' : 'about '}${fmt(amount)}',
              style: t.bodyAmount,
            ),
          ],
        ),
      );
    }

    Widget total(String label, Widget value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.item)),
          value,
        ],
      ),
    );

    Widget totals(MonthPlan p) {
      final gp = p.goalProgress;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Hairline(),
          const SizedBox(height: 8),
          total(
            'Expected in',
            MoneyText(
              p.expectedIn,
              key: const Key('plan-expected-in'),
              style: t.bodyAmount,
            ),
          ),
          total(
            'Planned out',
            MoneyText(
              p.plannedOut,
              key: const Key('plan-planned-out'),
              style: t.bodyAmount,
            ),
          ),
          total(
            'Left to save',
            MoneyText(
              p.leftToSave,
              key: const Key('plan-left-to-save'),
              style: t.bodyAmount,
            ),
          ),
          if (gp != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Savings goal', style: t.item),
                        const SizedBox(height: 2),
                        MaskedText(
                          gp.needsIncome
                              ? 'Needs expected income'
                              : gp.reached
                              ? 'On track'
                              : '${fmt(gp.toGo)} short',
                          key: const Key('plan-goal-status'),
                          style: t.caption.copyWith(
                            color: gp.reached ? c.accent : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  gp.needsIncome
                      ? MaskedText(goalLabel(s, gp.goal), style: t.caption)
                      : MoneyText(gp.target, style: t.bodyAmount),
                ],
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconKeycap(
          PixelIcons.chevronLeft,
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Plan'),
      ),
      body: MaxWidth(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconKeycap(
                    PixelIcons.chevronLeft,
                    kind: KeycapKind.neutral,
                    tooltip: 'Previous month',
                    haptic: Haptic.selection,
                    onPressed: month.isAfter(cur) ? () => _go(-1) : null,
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(month),
                      textAlign: TextAlign.center,
                      style: t.title,
                    ),
                  ),
                  IconKeycap(
                    PixelIcons.chevronRight,
                    kind: KeycapKind.neutral,
                    tooltip: 'Next month',
                    haptic: Haptic.selection,
                    onPressed: month.isBefore(_addMonths(cur, 12))
                        ? () => _go(1)
                        : null,
                  ),
                ],
              ),
            ),
            if (plan != null) ...[
              section('Income', plan.income, 'No income categories yet.', carried(plan)),
              section('Expenses', plan.expense, 'No expense categories yet.'),
              totals(plan),
            ],
          ],
        ),
      ),
    );
  }
}
