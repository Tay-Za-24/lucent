import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/plan.dart';
import '../data/store.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';

/// Caption for when saving a usual amount would overwrite a later change.
Future<String?> laterChangeNote(
  AppStore s,
  String categoryId,
  DateTime from,
) async {
  final later = await s.laterBaseChanges(categoryId, from);
  if (later.isEmpty) return null;
  final first = DateFormat('MMMM yyyy').format(later.first.month);
  if (later.length > 1) {
    return 'This replaces ${later.length} changes planned from $first on.';
  }
  final amountText = later.first.amount == null
      ? 'no amount'
      : shownMoney(s, later.first.amount!);
  return 'This replaces the change to $amountText planned from $first.';
}

/// One editable row of the split in the amount dialog.
class _PartRow {
  _PartRow(String name, String amount)
    : name = TextEditingController(text: name),
      amount = TextEditingController(text: amount);
  final TextEditingController name;
  final TextEditingController amount;
  String? nameError;
  String? amountError;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

/// Edits a category's amount for [month]: either only that month, or the
/// usual amount from that month on.
Future<void> showAmountEditor(
  BuildContext context, {
  required Category category,
  required DateTime month,
  required int? amount,
  required bool own,
  required bool defaultUsual,
}) async {
  final s = StoreScope.read(context);
  if (s.month != s.currentMonth) {
    await s.refreshMonth();
    if (!context.mounted) return;
  }
  final label = DateFormat('MMMM yyyy').format(month);
  final income = category.kind == Kind.income;
  final ctl = TextEditingController(
    text: amount == null ? '' : amountToInput(amount, s.decimals),
  );
  final usualAmount = await s.baseAmount(category.id, month);
  final note = await laterChangeNote(s, category.id, month);
  final initialParts = await s.partsFor(category.id, month);
  if (!context.mounted) return;
  final rows = [
    for (final p in initialParts)
      _PartRow(p.name, amountToInput(p.amount, s.decimals)),
  ];
  var usual = defaultUsual;
  String? error;
  await showLucentDialog<void>(
    context,
    builder: (ctx) => _DisposeWith(
      onDispose: () {
        for (final r in rows) {
          r.dispose();
        }
      },
      child: StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> save() async {
            int? v;
            if (ctl.text.trim().isNotEmpty) {
              v = parseAmount(ctl.text, s.decimals);
              if (v == null) {
                fireHaptic(Haptic.heavy);
                setState(
                  () => error =
                      'Enter an amount greater than zero, or leave it empty',
                );
                return;
              }
            }
            final parts = <BudgetPart>[];
            if (v != null) {
              var bad = false;
              for (final r in rows) {
                final name = r.name.text.trim();
                if (name.isEmpty && r.amount.text.trim().isEmpty) continue;
                final amt = parseAmount(r.amount.text, s.decimals);
                r.nameError = partNameError(name);
                r.amountError = amt == null ? 'Enter an amount' : null;
                if (r.nameError != null || amt == null) {
                  bad = true;
                } else {
                  parts.add((name: name, amount: amt));
                }
              }
              if (bad) {
                fireHaptic(Haptic.heavy);
                setState(() {});
                return;
              }
            }
            if (usual == defaultUsual &&
                v == amount &&
                listEquals(parts, initialParts)) {
              // Nothing changed, not even the choice: write nothing, so an
              // idle Save neither pins the usual amount to this month nor
              // replaces later changes.
              if (ctx.mounted) Navigator.pop(ctx);
              return;
            }
            fireHaptic(Haptic.medium);
            if (usual) {
              await s.setBase(category.id, v, from: month, parts: parts);
            } else {
              await s.setMonthAmount(category.id, month, v, parts: parts);
            }
            if (ctx.mounted) Navigator.pop(ctx);
          }

          final total = parseAmount(ctl.text, s.decimals);
          final c = ctx.colors;
          final t = ctx.text;
          // Label (one line, scaled) plus the 8px gap above the box.
          final labelBlock =
              MediaQuery.textScalerOf(
                ctx,
              ).scale(t.label.fontSize! * (t.label.height ?? 1)) +
              Space.s2;

          Widget remainder() {
            final used = rows.fold<int>(
              0,
              (sum, r) => sum + (parseAmount(r.amount.text, s.decimals) ?? 0),
            );
            final rest = total! - used;
            final String text;
            final Color color;
            if (rest > 0) {
              text = 'Not split yet ${shownMoney(s, rest)}';
              color = c.ink2;
            } else if (rest == 0) {
              text = 'Fully split';
              color = c.accent;
            } else {
              text = 'Over by ${shownMoney(s, -rest)}';
              color = c.over;
            }
            return MaskedText(
              text,
              key: const Key('split-remainder'),
              style: t.caption.copyWith(color: color),
              textAlign: TextAlign.end,
            );
          }

          Widget partRow(int i) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LucentField(
                  fieldKey: Key('part-name-$i'),
                  label: 'Name',
                  controller: rows[i].name,
                  error: rows[i].nameError,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(maxPartName),
                  ],
                  onChanged: (_) => setState(() => rows[i].nameError = null),
                ),
              ),
              const SizedBox(width: Space.s2),
              SizedBox(
                width: 128,
                child: LucentField(
                  fieldKey: Key('part-amount-$i'),
                  label: 'Amount',
                  controller: rows[i].amount,
                  error: rows[i].amountError,
                  money: true,
                  prefix: s.currency.isEmpty ? null : s.currency,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: s.decimals > 0,
                  ),
                  inputFormatters: [AmountInputFormatter(s.decimals)],
                  onChanged: (_) => setState(() => rows[i].amountError = null),
                ),
              ),
              const SizedBox(width: Space.s1),
              Padding(
                padding: EdgeInsets.only(top: labelBlock),
                child: IconKeycap(
                  PixelIcons.close,
                  key: Key('remove-part-$i'),
                  tooltip: 'Remove part',
                  onPressed: () => setState(() => rows.removeAt(i).dispose()),
                ),
              ),
            ],
          );

          return LucentDialog(
            title: '${category.name} · $label',
            leading: own
                ? LucentButton(
                    'Use usual (${usualAmount == null ? 'none' : shownMoney(s, usualAmount)})',
                    kind: KeycapKind.ghost,
                    onPressed: () async {
                      await s.clearMonthAmount(category.id, month);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  )
                : null,
            actions: [
              LucentButton(
                'Cancel',
                kind: KeycapKind.ghost,
                onPressed: () => Navigator.pop(ctx),
              ),
              LucentButton(
                'Save',
                kind: KeycapKind.primary,
                haptic: Haptic.none,
                onPressed: save,
              ),
            ],
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LucentField(
                  fieldKey: const Key('amount-field'),
                  label: income ? 'Expected income' : 'Limit',
                  helper: 'Leave empty for none.',
                  error: error,
                  prefix: s.currency.isEmpty ? null : s.currency,
                  money: true,
                  autofocus: true,
                  controller: ctl,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: s.decimals > 0,
                  ),
                  inputFormatters: [AmountInputFormatter(s.decimals)],
                  onChanged: (_) => setState(() => error = null),
                  onSubmitted: (_) => save(),
                ),
                const SizedBox(height: Space.s5),
                ChoiceSegments<bool>(
                  value: usual,
                  onChanged: (v) => setState(() => usual = v),
                  options: [
                    ChoiceOption(
                      false,
                      key: const Key('only-month'),
                      label: 'Only',
                      detail: label,
                    ),
                    ChoiceOption(
                      true,
                      key: const Key('usual-from'),
                      label: 'Usual from',
                      detail: '$label on',
                    ),
                  ],
                ),
                if (usual && note != null) ...[
                  const SizedBox(height: Space.s2),
                  MaskedText(note, style: t.caption),
                ],
                if (total != null) ...[
                  const SizedBox(height: Space.s5),
                  const Hairline(indent: 0),
                  const SizedBox(height: Space.s4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const LabelText('Split'),
                      const SizedBox(width: Space.s2),
                      Expanded(
                        child: rows.isEmpty
                            ? const SizedBox.shrink()
                            : remainder(),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s3),
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: Space.s3),
                    partRow(i),
                  ],
                  if (rows.isNotEmpty) const SizedBox(height: Space.s3),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: LucentButton(
                      'Add a part',
                      key: const Key('add-part'),
                      kind: KeycapKind.ghost,
                      icon: PixelIcons.plus,
                      onPressed: () =>
                          setState(() => rows.add(_PartRow('', ''))),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Runs [onDispose] once the dialog has left the tree (after its exit
/// animation), when the part controllers are no longer in use.
class _DisposeWith extends StatefulWidget {
  const _DisposeWith({required this.onDispose, required this.child});
  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_DisposeWith> createState() => _DisposeWithState();
}

class _DisposeWithState extends State<_DisposeWith> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
