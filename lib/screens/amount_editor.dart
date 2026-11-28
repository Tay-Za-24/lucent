import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Caption for when saving a usual amount would overwrite a later change.
Future<String?> laterChangeNote(
    AppStore s, String categoryId, DateTime from) async {
  final later = await s.laterBaseChange(categoryId, from);
  if (later == null) return null;
  final amountText = later.amount == null
      ? 'no amount'
      : formatMoney(later.amount!, s.currency, s.decimals);
  return 'This replaces the change to $amountText planned from '
      '${DateFormat('MMMM yyyy').format(later.month)}.';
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
  final label = DateFormat('MMMM yyyy').format(month);
  final income = category.kind == Kind.income;
  final ctl = TextEditingController(
    text: amount == null ? '' : amountToInput(amount, s.decimals),
  );
  final usualAmount = await s.baseAmount(category.id, month);
  final note = await laterChangeNote(s, category.id, month);
  if (!context.mounted) return;
  var usual = defaultUsual;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Future<void> save() async {
          int? v;
          if (ctl.text.trim().isNotEmpty) {
            v = parseAmount(ctl.text, s.decimals);
            if (v == null) {
              setState(() => error = 'Enter an amount greater than zero, or leave it empty');
              return;
            }
          }
          if (usual) {
            await s.setBase(category.id, v, from: month);
          } else {
            await s.setMonthAmount(category.id, month, v);
          }
          if (ctx.mounted) Navigator.pop(ctx);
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
                  keyboardType: TextInputType.numberWithOptions(decimal: s.decimals > 0),
                  inputFormatters: [AmountInputFormatter(s.decimals)],
                  style: ctx.text.bodyAmount,
                  decoration: InputDecoration(
                    labelText: income ? 'Expected income' : 'Limit',
                    prefixText: s.currency.isEmpty ? null : '${s.currency} ',
                    errorText: error,
                  ),
                  onChanged: (_) {
                    if (error != null) setState(() => error = null);
                  },
                  onSubmitted: (_) => save(),
                ),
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
                if (usual && note != null) Text(note, style: ctx.text.caption),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: save, child: const Text('Save')),
          ],
        );
      },
    ),
  );
}
