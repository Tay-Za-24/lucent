import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/plan.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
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
      defaultUsual: false,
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
    String fmt(int v) => formatMoney(v, s.currency, s.decimals);

    Widget row(PlanRow r) => ListTile(
          leading: CategoryDot(r.category),
          title: Text(r.category.name, style: t.body),
          subtitle: r.parts.isEmpty
              ? null
              : Text(
                  [
                    for (final p in r.parts.take(3)) '${p.name} ${fmt(p.amount)}',
                    if (r.parts.length > 3) '+${r.parts.length - 3} more',
                  ].join(' · '),
                  style: t.caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              r.amount == null
                  ? Text('—', style: t.bodyAmount)
                  : MoneyText(r.amount!, style: t.bodyAmount),
              if (r.amount != null || r.own)
                Text(r.own ? 'this month' : 'usual', style: t.caption),
            ],
          ),
          onTap: () => _edit(r),
        );

    Widget section(String title, List<PlanRow> rows, String empty) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(title),
            if (rows.isEmpty) EmptyState(empty) else ...rows.map(row),
          ],
        );

    Widget total(String label, Widget value) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.body)),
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
          total('Expected in',
              MoneyText(p.expectedIn, key: const Key('plan-expected-in'), style: t.bodyAmount)),
          total('Planned out',
              MoneyText(p.plannedOut, key: const Key('plan-planned-out'), style: t.bodyAmount)),
          total('Left to save',
              MoneyText(p.leftToSave, key: const Key('plan-left-to-save'), style: t.bodyAmount)),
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
                        Text('Savings goal', style: t.body),
                        const SizedBox(height: 2),
                        Text(
                          gp.needsIncome
                              ? 'Needs expected income'
                              : gp.reached
                                  ? 'On track'
                                  : '${fmt(gp.toGo)} short',
                          key: const Key('plan-goal-status'),
                          style: t.caption.copyWith(
                              color: gp.reached ? c.accent : null),
                        ),
                      ],
                    ),
                  ),
                  gp.needsIncome
                      ? Text(goalLabel(gp.goal, s.currency, s.decimals), style: t.caption)
                      : MoneyText(gp.target, style: t.bodyAmount),
                ],
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Plan')),
      body: MaxWidth(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: month.isAfter(cur) ? () => _go(-1) : null,
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(month),
                      textAlign: TextAlign.center,
                      style: t.title,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: month.isBefore(_addMonths(cur, 12)) ? () => _go(1) : null,
                  ),
                ],
              ),
            ),
            if (plan != null) ...[
              section('Income', plan.income, 'No income categories yet.'),
              section('Expenses', plan.expense, 'No expense categories yet.'),
              totals(plan),
            ],
          ],
        ),
      ),
    );
  }
}
