import 'package:flutter/material.dart';

import '../data/store.dart';
import '../theme.dart';
import '../widgets/budget_ring.dart';
import '../widgets/common.dart';
import '../widgets/pixel.dart';
import 'amount_editor.dart';
import 'plan.dart';

/// Monthly limits per expense category: spent vs limit and what's left.
class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final lines = s.budgetLines();
    final withLimit = lines.where((l) => l.limit != null);
    final totalLimit = withLimit.fold<int>(0, (a, l) => a + l.limit!);
    final totalSpent = withLimit.fold<int>(0, (a, l) => a + l.spent);
    final ring = s.budgetDisplay == BudgetDisplay.ring;
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        const MonthTitle(),
        InkWell(
          key: const Key('plan-ahead'),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen())),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Plan ahead', style: t.item),
                      const SizedBox(height: 2),
                      Text(
                        'Set next months\u2019 limits and expected income',
                        style: t.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                PixelIcon(
                  PixelIcons.chevronRight,
                  size: 16,
                  color: context.colors.ink2,
                ),
              ],
            ),
          ),
        ),
        if (ring) BudgetRing(lines: lines, totalLimit: totalLimit),
        if (!ring && withLimit.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              totalLimit - totalSpent >= 0 ? 'Left this month' : 'Over budget',
              style: t.caption,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: MoneyText(
                (totalLimit - totalSpent).abs(),
                style: t.headlineAmount,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: MaskedText(
              '${shownMoney(s, totalSpent)} of '
              '${shownMoney(s, totalLimit)} spent',
              style: t.caption,
            ),
          ),
        ],
        const SectionTitle('Expense categories'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Tap a category to set its monthly limit.',
            style: t.caption,
          ),
        ),
        if (lines.isEmpty)
          const EmptyState('No expense categories yet. Add one in Settings.'),
        for (var i = 0; i < lines.length; i++) ...[
          const Hairline(indent: 0),
          BudgetRow(
            line: lines[i],
            showBar: !ring,
            onTap: () => showAmountEditor(
              context,
              category: lines[i].category,
              month: s.currentMonth,
              amount: lines[i].limit,
              own: s.ownThisMonth.contains(lines[i].category.id),
              defaultUsual: !s.ownThisMonth.contains(lines[i].category.id),
            ),
          ),
        ],
        if (lines.isNotEmpty) const Hairline(indent: 0),
      ],
    );
  }
}
