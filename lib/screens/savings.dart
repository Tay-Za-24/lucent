import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/plan.dart';
import '../data/savings.dart';
import '../data/store.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';

/// Opens the Savings screen.
void openSavings(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const SavingsScreen()));

/// The name shown for a part id (null = not split yet). Archived parts keep
/// their name.
String savingsPartName(AppStore s, String? id) {
  if (id == null) return 'not split yet';
  for (final p in s.allSavingsParts) {
    if (p.id == id) return p.name;
  }
  return 'not split yet';
}

/// How a history row reads, e.g. "Took out from Travel · Trip".
String describeSavings(AppStore s, HistoryItem h) {
  switch (h) {
    case MoveItem(:final move):
      final String what;
      switch (move.kind) {
        case MoveKind.add:
          what = move.toPart == null ? 'Added' : 'Added to ${savingsPartName(s, move.toPart)}';
        case MoveKind.take:
          what = 'Took out from ${savingsPartName(s, move.fromPart)}';
        case MoveKind.move:
          what = move.toPart != null
              ? 'Moved to ${savingsPartName(s, move.toPart)}'
              : 'Moved from ${savingsPartName(s, move.fromPart)}';
      }
      return move.note == null ? what : '$what · ${move.note}';
    case LeftoverItem(:final month):
      return '${DateFormat('MMMM').format(month)} leftover';
  }
}

/// Balances after removing [move] from the log, for the parts that would go
/// below zero: part id -> how far below.
Map<String?, int> belowZeroWithout(AppStore s, SavingsMove move) {
  final after = Map<String?, int>.of(s.savingsBalances);
  String? key(String? id) => after.containsKey(id) ? id : null;
  void bump(String? id, int by) => after[key(id)] = after[key(id)]! + by;
  switch (move.kind) {
    case MoveKind.add:
      bump(move.toPart, -move.amount);
    case MoveKind.take:
      bump(move.fromPart, move.amount);
    case MoveKind.move:
      bump(move.fromPart, move.amount);
      bump(move.toPart, -move.amount);
  }
  return {
    for (final e in after.entries)
      if (e.value < 0 && e.value < (s.savingsBalances[e.key] ?? 0)) e.key: -e.value,
  };
}

/// "{part} will be {amount} below zero." for each part in [below].
String belowZeroText(AppStore s, Map<String?, int> below) => below.entries
    .map((e) {
      final name = savingsPartName(s, e.key);
      final cap = name[0].toUpperCase() + name.substring(1);
      return '$cap will be ${shownMoney(s, e.value)} below zero.';
    })
    .join(' ');

/// The savings total, its parts, Add money / Take out / Split, and history.
class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final notSplit = s.savingsBalances[null] ?? 0;

    Widget partRow(String name, int amount, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(child: Text(name, style: t.item.copyWith(color: color))),
              const SizedBox(width: 12),
              MoneyText(amount, style: t.bodyAmount, color: color),
            ],
          ),
        );

    final parts = <Widget>[
      for (final p in s.savingsParts)
        partRow(
          p.name,
          s.savingsBalances[p.id] ?? 0,
          color: (s.savingsBalances[p.id] ?? 0) < 0 ? c.over : null,
        ),
      if (notSplit < 0)
        partRow('Over-split by', -notSplit, color: c.over)
      else if (notSplit > 0 || s.savingsParts.isEmpty)
        partRow('Not split yet', notSplit, color: c.ink2),
    ];

    final history = s.book.history;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconKeycap(
          PixelIcons.chevronLeft,
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Savings'),
      ),
      body: MaxWidth(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: const LabelText('Total'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.6,
                  child: MoneyText(s.savingsTotal, style: t.displayAmount),
                ),
              ),
            ),
            const SizedBox(height: Space.s5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: Space.s2,
                runSpacing: Space.s2,
                children: [
                  LucentButton(
                    'Add money',
                    key: const Key('add-money'),
                    icon: PixelIcons.plus,
                    onPressed: () => showAddMoney(context),
                  ),
                  LucentButton(
                    'Take out',
                    key: const Key('take-out'),
                    onPressed: s.savingsTotal > 0 ? () => showTakeOut(context) : null,
                  ),
                  LucentButton(
                    'Split',
                    key: const Key('split-savings'),
                    onPressed: () => showSplitSavings(context),
                  ),
                ],
              ),
            ),
            const SectionTitle('Parts'),
            for (var i = 0; i < parts.length; i++) ...[
              if (i > 0) const Hairline(),
              parts[i],
            ],
            const SectionTitle('History'),
            Column(
              key: const Key('savings-history'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (history.isEmpty) const EmptyState('Nothing yet.'),
                for (var i = 0; i < history.length; i++) ...[
                  if (i > 0) const Hairline(),
                  _HistoryRow(item: history[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});
  final HistoryItem item;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final h = item;
    final Widget amount = switch (h) {
      MoveItem(:final move) when move.kind == MoveKind.move =>
        MoneyText(move.amount, style: t.bodyAmount, color: c.ink2),
      _ => MoneyText(
          h.signedAmount,
          style: t.bodyAmount,
          plus: h.signedAmount > 0,
          color: h.signedAmount > 0 ? c.accent : null,
        ),
    };
    return InkWell(
      onTap: h is MoveItem ? () => _confirmDelete(context, h.move) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(describeSavings(s, h), style: t.item),
                  const SizedBox(height: 2),
                  Text(DateFormat('d MMM yyyy').format(h.date), style: t.caption),
                ],
              ),
            ),
            const SizedBox(width: 12),
            amount,
          ],
        ),
      ),
    );
  }
}

Future<void> _confirmDelete(BuildContext context, SavingsMove move) async {
  final s = StoreScope.read(context);
  final below = belowZeroWithout(s, move);
  await showLucentDialog<void>(
    context,
    builder: (ctx) => LucentDialog(
      title: 'Delete this?',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          MaskedText(
            '${describeSavings(s, MoveItem(move))}, '
            '${shownMoney(s, move.amount)} on ${DateFormat('d MMM yyyy').format(move.date)}.',
            style: ctx.text.body,
          ),
          if (below.isNotEmpty) ...[
            const SizedBox(height: Space.s3),
            MaskedText(
              belowZeroText(s, below),
              key: const Key('below-zero-warning'),
              style: ctx.text.body.copyWith(color: ctx.colors.over),
            ),
          ],
        ],
      ),
      actions: [
        LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
        LucentButton(
          'Delete',
          kind: KeycapKind.primary,
          haptic: Haptic.none,
          onPressed: () async {
            fireHaptic(Haptic.medium);
            await s.deleteSavingsMove(move.id);
            if (ctx.mounted) Navigator.pop(ctx);
          },
        ),
      ],
    ),
  );
}

/// Add money: from outside the monthly budget. Never touches a month.
Future<void> showAddMoney(BuildContext context, {String? note}) =>
    _showMoveDialog(context, take: false, note: note);

/// Take out: counts as money in for the month of its date.
Future<void> showTakeOut(BuildContext context) => _showMoveDialog(context, take: true);

Future<void> _showMoveDialog(BuildContext context, {required bool take, String? note}) async {
  final s = StoreScope.read(context);
  final amountCtl = TextEditingController();
  final noteCtl = TextEditingController(text: note ?? '');
  final today = s.today;
  var date = today;
  // Take out starts on the part holding the most.
  String? part;
  if (take) {
    var best = s.savingsBalances[null] ?? 0;
    for (final p in s.savingsParts) {
      final b = s.savingsBalances[p.id] ?? 0;
      if (b > best) {
        best = b;
        part = p.id;
      }
    }
  }
  String? error;
  await showLucentDialog<void>(
    context,
    builder: (ctx) => _DisposeWith(
      onDispose: () {
        amountCtl.dispose();
        noteCtl.dispose();
      },
      child: StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> save() async {
            final v = parseAmount(amountCtl.text, s.decimals);
            if (v == null) {
              fireHaptic(Haptic.heavy);
              setState(() => error = 'Enter an amount greater than zero');
              return;
            }
            final has = s.savingsBalances[part] ?? 0;
            if (take && v > has) {
              fireHaptic(Haptic.heavy);
              setState(() => error =
                  'Only ${shownMoney(s, has < 0 ? 0 : has)} in ${savingsPartName(s, part)}');
              return;
            }
            fireHaptic(Haptic.medium);
            if (take) {
              await s.takeSavings(amount: v, partId: part, date: date, note: noteCtl.text);
            } else {
              await s.addSavings(amount: v, partId: part, date: date, note: noteCtl.text);
            }
            if (ctx.mounted) Navigator.pop(ctx);
          }

          Widget option(String? id, String label) => Keycap(
                selected: part == id,
                haptic: Haptic.selection,
                onPressed: () => setState(() {
                  part = id;
                  error = null;
                }),
                child: Text(label),
              );

          return LucentDialog(
            title: take ? 'Take out' : 'Add money',
            actions: [
              LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
              LucentButton('Save', kind: KeycapKind.primary, haptic: Haptic.none, onPressed: save),
            ],
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LucentField(
                  fieldKey: const Key('amount-field'),
                  label: 'Amount',
                  helper: take ? 'Counts as money in for its month.' : 'Doesn’t change any month’s In or Out.',
                  error: error,
                  prefix: s.currency.isEmpty ? null : s.currency,
                  money: true,
                  autofocus: true,
                  controller: amountCtl,
                  keyboardType: TextInputType.numberWithOptions(decimal: s.decimals > 0),
                  inputFormatters: [AmountInputFormatter(s.decimals)],
                  onChanged: (_) => setState(() => error = null),
                ),
                if (s.savingsParts.isNotEmpty) ...[
                  const SizedBox(height: Space.s5),
                  LabelText(take ? 'From' : 'Into'),
                  const SizedBox(height: Space.s2),
                  Wrap(
                    key: const Key('savings-part-picker'),
                    spacing: Space.s2,
                    runSpacing: Space.s2,
                    children: [
                      for (final p in s.savingsParts) option(p.id, p.name),
                      option(null, 'Not split yet'),
                    ],
                  ),
                ],
                const SizedBox(height: Space.s5),
                const LabelText('Date'),
                const SizedBox(height: Space.s2),
                Align(
                  alignment: Alignment.centerLeft,
                  child: LucentButton(
                    DateFormat('EEE, d MMM yyyy').format(date),
                    icon: PixelIcons.calendar,
                    onPressed: () async {
                      final end = DateTime(today.year, today.month + 1, 0);
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: date.isAfter(end) ? date : end,
                      );
                      if (d != null) setState(() => date = d);
                    },
                  ),
                ),
                const SizedBox(height: Space.s5),
                LucentField(
                  label: 'Note (optional)',
                  controller: noteCtl,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// One editable row of the savings split.
class _SplitRow {
  _SplitRow(this.id, String name, String amount, this.initialAmount)
      : name = TextEditingController(text: name),
        amount = TextEditingController(text: amount);
  final String? id;
  final TextEditingController name;
  final TextEditingController amount;

  /// The part's balance when the dialog opened (existing parts only).
  final int? initialAmount;
  String? nameError;
  String? amountError;

  /// The amount this row asks for: an existing part left empty keeps a
  /// balance below zero as it is.
  int? value(int decimals) {
    final text = amount.text.trim();
    if (text.isEmpty && id != null && (initialAmount ?? 0) < 0) return initialAmount;
    // An existing part may be emptied (0) to return its money.
    if (text.isEmpty) return id == null ? null : 0;
    return parseAmount(text, decimals) ?? (_isZero(text) ? 0 : null);
  }

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

bool _isZero(String text) => RegExp(r'^[0.,\s]+$').hasMatch(normalizeDigits(text));

/// Splits savings into named parts, like a category's split.
Future<void> showSplitSavings(BuildContext context) async {
  final s = StoreScope.read(context);
  final rows = [
    for (final p in s.savingsParts)
      _SplitRow(
        p.id,
        p.name,
        (s.savingsBalances[p.id] ?? 0) > 0 ? amountToInput(s.savingsBalances[p.id]!, s.decimals) : '',
        s.savingsBalances[p.id] ?? 0,
      ),
  ];
  final total = s.savingsTotal;
  final oldSum = s.savingsParts.fold(0, (sum, p) => sum + (s.savingsBalances[p.id] ?? 0));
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
          final c = ctx.colors;
          final t = ctx.text;
          final used = rows.fold<int>(0, (sum, r) => sum + (r.value(s.decimals) ?? 0));
          final rest = total - used;

          Future<void> save() async {
            final out = <SplitRow>[];
            var bad = false;
            for (final r in rows) {
              final name = r.name.text.trim();
              if (r.id == null && name.isEmpty && r.amount.text.trim().isEmpty) continue;
              final v = r.value(s.decimals);
              r.nameError = partNameError(name);
              r.amountError = v == null ? 'Enter an amount' : null;
              if (r.nameError != null || v == null) {
                bad = true;
              } else {
                out.add((id: r.id, name: name, amount: v));
              }
            }
            final sum = out.fold(0, (a, r) => a + r.amount);
            if (bad || (sum > total && sum > oldSum)) {
              fireHaptic(Haptic.heavy);
              setState(() {});
              return;
            }
            fireHaptic(Haptic.medium);
            await s.saveSplit(out);
            if (ctx.mounted) Navigator.pop(ctx);
          }

          final String restText;
          final Color restColor;
          if (rest > 0) {
            restText = 'Not split yet ${shownMoney(s, rest)}';
            restColor = c.ink2;
          } else if (rest == 0) {
            restText = 'Fully split';
            restColor = c.accent;
          } else {
            restText = 'Over by ${shownMoney(s, -rest)}';
            restColor = c.over;
          }
          final labelBlock =
              MediaQuery.textScalerOf(ctx).scale(t.label.fontSize! * (t.label.height ?? 1)) + Space.s2;

          Widget partRow(int i) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: LucentField(
                      fieldKey: Key('part-name-$i'),
                      label: 'Name',
                      controller: rows[i].name,
                      error: rows[i].nameError,
                      inputFormatters: [LengthLimitingTextInputFormatter(maxPartName)],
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
                      keyboardType: TextInputType.numberWithOptions(decimal: s.decimals > 0),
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
            title: 'Split savings',
            actions: [
              LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
              LucentButton('Save', kind: KeycapKind.primary, haptic: Haptic.none, onPressed: save),
            ],
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const LabelText('Total'),
                    const SizedBox(width: Space.s2),
                    Expanded(
                      child: MaskedText(
                        shownMoney(s, total),
                        style: t.bodyAmount,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s2),
                MaskedText(
                  restText,
                  key: const Key('split-remainder'),
                  style: t.caption.copyWith(color: restColor),
                  textAlign: TextAlign.end,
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
                    onPressed: () => setState(() => rows.add(_SplitRow(null, '', '', null))),
                  ),
                ),
                const SizedBox(height: Space.s2),
                Text('Removing a part returns its money to not split yet.', style: t.caption),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Runs [onDispose] once the dialog has left the tree.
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
