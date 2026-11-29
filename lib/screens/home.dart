import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'goal_editor.dart';

/// Month overview: Net (large), In and Out, then budget progress.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final goal = s.goalProgress;
    final lines = s.budgetLines().where((l) => l.limit != null).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Row(
          children: [
            const Expanded(child: MonthTitle()),
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 8),
              child: IconKeycap(
                s.hideAmounts ? PixelIcons.eyeOff : PixelIcons.eye,
                key: const Key('toggle-amounts'),
                tooltip: s.hideAmounts ? 'Show amounts' : 'Hide amounts',
                onPressed: () => s.setHideAmounts(!s.hideAmounts),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('NET', style: t.label),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.6,
              child: MoneyText(s.net, style: t.displayAmount),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Figure(
                  label: 'IN',
                  sub: s.expectedIn == null ? null : 'of ${shownMoney(s, s.expectedIn!)} expected',
                  child: MoneyText(s.totalIn, style: t.bodyAmount, plus: s.totalIn > 0, color: c.accent),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Figure(label: 'OUT', child: MoneyText(s.totalOut, style: t.bodyAmount)),
              ),
            ],
          ),
        ),
        SectionTitle(
          'Savings goal',
          trailing: goal == null || goal.needsIncome
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: MaskedText(
                    '${shownMoney(s, goal.saved)} / ${shownMoney(s, goal.target)}',
                    style: t.label.copyWith(color: c.ink),
                    maxLines: 1,
                  ),
                ),
        ),
        if (goal != null)
          GoalRow(progress: goal, celebrate: true, onTap: () => showGoalEditor(context))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No savings goal yet. A fixed amount or a share of income each month.',
                  style: t.caption,
                ),
                const SizedBox(height: Space.s3),
                LucentButton('Set goal', onPressed: () => showGoalEditor(context)),
              ],
            ),
          ),
        const SectionTitle('Budgets'),
        if (lines.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('No budgets set for this month. Add limits in the Budgets tab.',
                style: t.body.copyWith(color: c.ink2)),
          )
        else
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const Hairline(),
            BudgetRow(line: lines[i]),
          ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.child, this.sub});
  final String label;
  final Widget child;
  final String? sub;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.label),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child),
          if (sub != null) ...[
            const SizedBox(height: 2),
            MaskedText(sub!, key: const Key('expected-in'), style: context.text.caption),
          ],
        ],
      );
}
