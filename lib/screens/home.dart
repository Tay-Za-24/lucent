import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'goal_editor.dart';
import 'leftover_card.dart';
import 'savings.dart';

/// Month overview: Net (large), In and Out, then budget progress.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.celebrate = true});

  /// Whether the goal glint may play (false while Home is on another tab).
  final bool celebrate;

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
        if (s.leftoverCard case final card?) LeftoverCardView(card: card),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: const LabelText('Net'),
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
                  label: 'In',
                  sub: s.expectedIn == null ? null : 'of ${shownMoney(s, s.expectedIn!)} expected',
                  child: MoneyText(s.totalIn, style: t.bodyAmount, plus: s.totalIn > 0, color: c.accent),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Figure(label: 'Out', child: MoneyText(s.totalOut, style: t.bodyAmount)),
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
          GoalRow(progress: goal, celebrate: celebrate, onTap: () => showGoalEditor(context))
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
        SectionTitle(
          'Savings',
          trailing: s.hasSavings
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: MoneyText(
                    s.savingsTotal,
                    key: const Key('savings-total'),
                    style: t.label.copyWith(color: c.ink),
                  ),
                )
              : null,
        ),
        if (s.hasSavings)
          const _SavingsTree()
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How much have you saved so far?', style: t.caption),
                const SizedBox(height: Space.s3),
                LucentButton(
                  'Set starting amount',
                  key: const Key('set-starting-amount'),
                  onPressed: () => showAddMoney(context, note: 'Starting amount'),
                ),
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
          LabelText(label),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child),
          if (sub != null) ...[
            const SizedBox(height: 2),
            MaskedText(sub!, key: const Key('expected-in'), style: context.text.caption),
          ],
        ],
      );
}

/// Savings parts as a tree, "not split yet" last. Opens the Savings screen.
class _SavingsTree extends StatelessWidget {
  const _SavingsTree();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    TextStyle small(Color color) => t.item.copyWith(fontSize: 14, height: 20 / 14, color: color);
    final rest = s.savingsBalances[null] ?? 0;
    return InkWell(
      key: const Key('savings-section'),
      onTap: () => openSavings(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: TreeList(
          items: [
            for (final p in s.savingsParts)
              TreeItem(
                p.name,
                color: (s.savingsBalances[p.id] ?? 0) < 0 ? c.over : null,
                trailing: MoneyText(
                  s.savingsBalances[p.id] ?? 0,
                  style: small((s.savingsBalances[p.id] ?? 0) < 0 ? c.over : c.ink2),
                ),
              ),
            if (rest < 0)
              TreeItem(
                'over-split by',
                color: c.over,
                trailing: MoneyText(-rest, style: small(c.over)),
              )
            else
              TreeItem(
                'not split yet',
                color: c.ink3,
                trailing: MoneyText(rest, style: small(c.ink3)),
              ),
          ],
        ),
      ),
    );
  }
}
