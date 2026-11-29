import 'package:flutter/material.dart';

import '../data/models.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import 'amount_editor.dart';

/// Dialog to add a category, or rename / recolor / archive / delete one.
/// Every category also gets an optional usual monthly amount (limit or
/// expected income), from the current month onwards.
Future<void> showCategoryEditor(BuildContext context,
    {Category? existing, Kind kind = Kind.expense}) async {
  final s = StoreScope.read(context);
  if (s.month != s.currentMonth) {
    await s.refreshMonth();
    if (!context.mounted) return;
  }
  final name = TextEditingController(text: existing?.name ?? '');
  var k = existing?.kind ?? kind;
  var color = existing?.color ?? (s.categories.length % 8);
  var archived = existing?.archived ?? false;
  final inUse = existing != null && s.usedCategoryIds.contains(existing.id);
  final oldLimit = existing == null ? null : s.bases[existing.id];
  final limit = TextEditingController(
    text: oldLimit == null ? '' : amountToInput(oldLimit, s.decimals),
  );
  String? error;
  String? limitError;
  var limitChanged = false;
  final laterNote = existing == null
      ? null
      : await laterChangeNote(s, existing.id, s.currentMonth);
  if (!context.mounted) return;

  return showLucentDialog<void>(
    context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final c = ctx.colors;
      final t = ctx.text;
      Future<void> save() async {
        final n = name.text.trim();
        if (n.isEmpty) {
          fireHaptic(Haptic.heavy);
          setState(() => error = 'Enter a name');
          return;
        }
        final dup = s.categories.any((x) =>
            x.kind == k && x.id != existing?.id && x.name.toLowerCase() == n.toLowerCase());
        if (dup) {
          fireHaptic(Haptic.heavy);
          setState(() => error = 'That name is already used');
          return;
        }
        // Empty = no limit. Anything else must be a valid amount.
        int? newLimit;
        if (limit.text.trim().isNotEmpty) {
          newLimit = parseAmount(limit.text, s.decimals);
          if (newLimit == null) {
            fireHaptic(Haptic.heavy);
            setState(() => limitError = 'Enter an amount greater than zero, or leave it empty');
            return;
          }
        }
        fireHaptic(Haptic.medium);
        final String id;
        if (existing == null) {
          id = (await s.addCategory(n, k, color)).id;
        } else {
          id = existing.id;
          existing
            ..name = n
            ..color = color
            ..archived = archived;
          await s.updateCategory(existing);
        }
        if (newLimit != oldLimit) {
          await s.setBase(id, newLimit);
        }
        if (ctx.mounted) Navigator.pop(ctx);
      }

      return LucentDialog(
        title: existing == null ? 'New category' : 'Edit category',
        leading: existing != null && !inUse
            ? LucentButton(
                'Delete',
                kind: KeycapKind.ghost,
                onPressed: () async {
                  await s.deleteCategory(existing);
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
            if (existing == null) ...[
              ChoiceSegments<Kind>(
                value: k,
                onChanged: (v) => setState(() => k = v),
                options: const [
                  ChoiceOption(Kind.expense, label: 'Expense'),
                  ChoiceOption(Kind.income, label: 'Income'),
                ],
              ),
              const SizedBox(height: Space.s4),
            ],
            LucentField(
              label: 'Name',
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              error: error,
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
              onSubmitted: (_) => save(),
            ),
            const SizedBox(height: Space.s4),
            LucentField(
              fieldKey: const Key('category-limit'),
              label: k == Kind.income
                  ? 'Usual monthly income (optional)'
                  : 'Usual monthly limit (optional)',
              controller: limit,
              money: true,
              hint: 'None',
              prefix: s.currency.isEmpty ? null : s.currency,
              helper: 'From this month on. Leave empty for none.',
              error: limitError,
              keyboardType: TextInputType.numberWithOptions(decimal: s.decimals > 0),
              inputFormatters: [AmountInputFormatter(s.decimals)],
              onChanged: (_) {
                if (limitError != null) limitError = null;
                limitChanged = limit.text.trim().isEmpty
                    ? oldLimit != null
                    : parseAmount(limit.text, s.decimals) != oldLimit;
                setState(() {});
              },
              onSubmitted: (_) => save(),
            ),
            if (laterNote != null && limitChanged) ...[
              const SizedBox(height: Space.s1),
              MaskedText(laterNote, style: t.caption),
            ],
            const SizedBox(height: Space.s4),
            const LabelText('Color'),
            const SizedBox(height: Space.s2),
            Wrap(
              children: [
                for (var i = 0; i < 8; i++)
                  Semantics(
                    button: true,
                    selected: color == i,
                    label: 'Color ${i + 1}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        fireHaptic(Haptic.selection);
                        setState(() => color = i);
                      },
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.category(i),
                              border: color == i ? Border.all(color: c.ink, width: 2) : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (existing != null) ...[
              const SizedBox(height: Space.s4),
              ChoiceSegments<bool>(
                value: archived,
                onChanged: (v) => setState(() => archived = v),
                options: const [
                  ChoiceOption(false, label: 'Active'),
                  ChoiceOption(true, label: 'Archived'),
                ],
              ),
              const SizedBox(height: Space.s2),
              Text('Hidden when adding entries', style: t.caption),
              if (inUse) ...[
                const SizedBox(height: Space.s2),
                Text('Used by entries, so it can\u2019t be deleted. Archive it instead.',
                    style: t.caption),
              ],
            ],
          ],
        ),
      );
    }),
  );
}
