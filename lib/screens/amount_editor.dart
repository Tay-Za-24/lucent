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
      : formatMoney(later.first.amount!, s.currency, s.decimals);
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
  await showDialog<void>(
    context: context,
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
                setState(() {});
                return;
              }
            }
            if (!usual &&
                !own &&
                v == amount &&
                listEquals(parts, initialParts)) {
              // Nothing changed: don't turn the usual amount into this month's own.
              if (ctx.mounted) Navigator.pop(ctx);
              return;
            }
            if (usual) {
              await s.setBase(category.id, v, from: month, parts: parts);
            } else {
              await s.setMonthAmount(category.id, month, v, parts: parts);
            }
            if (ctx.mounted) Navigator.pop(ctx);
          }

          final total = parseAmount(ctl.text, s.decimals);

          Widget remainderText(BuildContext ctx) {
            final used = rows.fold<int>(
              0,
              (sum, r) => sum + (parseAmount(r.amount.text, s.decimals) ?? 0),
            );
            final rest = total! - used;
            final text = rest > 0
                ? 'Not split yet ${formatMoney(rest, s.currency, s.decimals)}'
                : rest == 0
                ? 'Fully split'
                : 'Over by ${formatMoney(-rest, s.currency, s.decimals)}';
            return Text(
              text,
              key: const Key('split-remainder'),
              style: rest < 0
                  ? ctx.text.caption.copyWith(color: ctx.colors.caution)
                  : ctx.text.caption,
            );
          }

          return AlertDialog(
            title: Text('${category.name} · $label'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const Key('amount-field'),
                    controller: ctl,
                    autofocus: true,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: s.decimals > 0,
                    ),
                    inputFormatters: [AmountInputFormatter(s.decimals)],
                    style: ctx.text.bodyAmount,
                    decoration: InputDecoration(
                      labelText: income ? 'Expected income' : 'Limit',
                      prefixText: s.currency.isEmpty ? null : '${s.currency} ',
                      helperText: 'Leave empty for none.',
                      errorText: error,
                    ),
                    onChanged: (_) => setState(() => error = null),
                    onSubmitted: (_) => save(),
                  ),
                  if (total != null) ...[
                    const SizedBox(height: 8),
                    Text('Split', style: ctx.text.label),
                    for (var i = 0; i < rows.length; i++)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              key: Key('part-name-$i'),
                              controller: rows[i].name,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(maxPartName),
                              ],
                              decoration: InputDecoration(
                                labelText: 'Name',
                                errorText: rows[i].nameError,
                              ),
                              onChanged: (_) =>
                                  setState(() => rows[i].nameError = null),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              key: Key('part-amount-$i'),
                              controller: rows[i].amount,
                              keyboardType: TextInputType.numberWithOptions(
                                decimal: s.decimals > 0,
                              ),
                              inputFormatters: [
                                AmountInputFormatter(s.decimals),
                              ],
                              style: ctx.text.bodyAmount,
                              decoration: InputDecoration(
                                prefixText: s.currency.isEmpty
                                    ? null
                                    : '${s.currency} ',
                                errorText: rows[i].amountError,
                              ),
                              onChanged: (_) =>
                                  setState(() => rows[i].amountError = null),
                            ),
                          ),
                          IconButton(
                            key: Key('remove-part-$i'),
                            icon: const Icon(Icons.close),
                            tooltip: 'Remove part',
                            onPressed: () =>
                                setState(() => rows.removeAt(i).dispose()),
                          ),
                        ],
                      ),
                    TextButton.icon(
                      key: const Key('add-part'),
                      icon: const Icon(Icons.add),
                      label: const Text('Add a part'),
                      onPressed: () =>
                          setState(() => rows.add(_PartRow('', ''))),
                    ),
                    if (rows.isNotEmpty) remainderText(ctx),
                  ],
                  RadioGroup<bool>(
                    groupValue: usual,
                    onChanged: (v) => setState(() => usual = v ?? usual),
                    child: Column(
                      children: [
                        RadioListTile<bool>(
                          key: const Key('only-month'),
                          contentPadding: EdgeInsets.zero,
                          title: Text('Only $label'),
                          value: false,
                        ),
                        RadioListTile<bool>(
                          key: const Key('usual-from'),
                          contentPadding: EdgeInsets.zero,
                          title: Text('Usual amount from $label on'),
                          value: true,
                        ),
                      ],
                    ),
                  ),
                  if (usual && note != null)
                    Text(note, style: ctx.text.caption),
                  if (own)
                    TextButton(
                      onPressed: () async {
                        await s.clearMonthAmount(category.id, month);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(
                        'Use usual (${usualAmount == null ? 'none' : formatMoney(usualAmount, s.currency, s.decimals)})',
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(onPressed: save, child: const Text('Save')),
            ],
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
