import 'package:flutter/material.dart';

import '../data/goal.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';

/// Dialog to set, change or remove the monthly savings goal.
Future<void> showGoalEditor(BuildContext context) {
  final s = StoreScope.read(context);
  final existing = s.goal;
  var kind = existing?.kind ?? GoalKind.amount;
  final ctl = TextEditingController(
    text: existing == null
        ? ''
        : existing.kind == GoalKind.amount
        ? amountToInput(existing.value, s.decimals)
        : '${existing.value}',
  );
  String? error;

  return showLucentDialog<void>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final t = ctx.text;
        Future<void> save() async {
          final int? v;
          if (kind == GoalKind.amount) {
            v = parseAmount(ctl.text, s.decimals);
            if (v == null) {
              fireHaptic(Haptic.heavy);
              return setState(() => error = 'Enter an amount');
            }
          } else {
            v = int.tryParse(normalizeDigits(ctl.text).trim());
            if (v == null || v < 1 || v > 100) {
              fireHaptic(Haptic.heavy);
              return setState(() => error = 'Enter a percentage from 1 to 100');
            }
          }
          fireHaptic(Haptic.medium);
          await s.setGoal(SavingsGoal(kind, v));
          if (ctx.mounted) Navigator.pop(ctx);
        }

        return LucentDialog(
          title: 'Savings goal',
          leading: existing != null
              ? LucentButton(
                  'Remove',
                  kind: KeycapKind.ghost,
                  onPressed: () async {
                    await s.setGoal(null);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                )
              : null,
          actions: [
            LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
            LucentButton('Save', kind: KeycapKind.primary, haptic: Haptic.none, onPressed: save),
          ],
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How much you want to keep each month. Saved means money in minus money out.',
                style: t.caption,
              ),
              const SizedBox(height: Space.s4),
              ChoiceSegments<GoalKind>(
                value: kind,
                onChanged: (v) => setState(() {
                  kind = v;
                  ctl.clear();
                  error = null;
                }),
                options: const [
                  ChoiceOption(GoalKind.amount, label: 'Amount'),
                  ChoiceOption(GoalKind.percent, label: '% of income'),
                ],
              ),
              const SizedBox(height: Space.s4),
              LucentField(
                fieldKey: const Key('goal-value'),
                label: kind == GoalKind.amount ? 'Amount per month' : 'Share of income',
                controller: ctl,
                autofocus: true,
                money: true,
                prefix: kind == GoalKind.amount && s.currency.isNotEmpty
                    ? s.currency
                    : null,
                suffix: kind == GoalKind.percent ? '%' : null,
                error: error,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: kind == GoalKind.amount && s.decimals > 0,
                ),
                inputFormatters: [
                  AmountInputFormatter(kind == GoalKind.amount ? s.decimals : 0),
                ],
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
                onSubmitted: (_) => save(),
              ),
              const SizedBox(height: Space.s2),
              Text(
                kind == GoalKind.amount
                    ? 'e.g. 200,000 a month.'
                    : 'Worked out from this month\u2019s total income.',
                style: t.caption,
              ),
            ],
          ),
        );
      },
    ),
  );
}
