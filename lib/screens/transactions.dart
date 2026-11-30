import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/savings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pixel.dart';
import 'entry_form.dart';
import 'savings.dart';

/// All entries of the selected month, grouped by day (newest first).
class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        const MonthTitle(),
        if (s.monthEntries.isEmpty && s.monthExtras.isEmpty)
          const EmptyState('No entries this month.\nTap + to add one.', crystal: true),
        ...entryDayGroups(context, s.monthEntries, extras: s.monthExtras),
      ],
    );
  }
}

/// Entries grouped by day (newest first) with each day's net. [extras]
/// (carried over, from savings) count as money in on their day.
/// [readOnly] rows can't be tapped (used by History).
List<Widget> entryDayGroups(
  BuildContext context,
  List<Entry> entries, {
  bool readOnly = false,
  List<ExtraIn> extras = const [],
}) {
  final t = context.text;
  final groups = <DateTime, List<Entry>>{};
  final extraGroups = <DateTime, List<ExtraIn>>{};
  for (final e in entries) {
    groups.putIfAbsent(e.date, () => []).add(e);
  }
  for (final x in extras) {
    final day = DateTime(x.date.year, x.date.month, x.date.day);
    extraGroups.putIfAbsent(day, () => []).add(x);
  }
  final days = {...groups.keys, ...extraGroups.keys}.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days) ...[
      SectionTitle(
        DateFormat('EEE, d MMM').format(day),
        trailing: Align(
          alignment: Alignment.centerRight,
          child: MoneyText(
            (groups[day] ?? const <Entry>[]).fold<int>(
                  0,
                  (a, e) => a + (e.kind == Kind.income ? e.amount : -e.amount),
                ) +
                (extraGroups[day] ?? const <ExtraIn>[]).fold<int>(0, (a, x) => a + x.amount),
            style: t.caption,
            plus: true,
          ),
        ),
      ),
      const Hairline(indent: 0),
      for (final x in extraGroups[day] ?? const <ExtraIn>[]) ...[
        _ExtraRow(x, readOnly: readOnly),
        const Hairline(),
      ],
      for (final e in groups[day] ?? const <Entry>[]) ...[
        _EntryRow(e, readOnly: readOnly),
        const Hairline(),
      ],
    ],
  ];
}

/// Money in that isn't an entry. Marked with the savings icon; opens the
/// Savings screen instead of the entry form.
class _ExtraRow extends StatelessWidget {
  const _ExtraRow(this.x, {this.readOnly = false});
  final ExtraIn x;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final carried = x.kind == ExtraKind.carried;
    final title = carried
        ? 'Carried over from ${DateFormat('MMMM').format(x.fromMonth!)}'
        : 'From savings';
    final String sub = carried
        ? 'Last month\u2019s leftover'
        : (x.note ?? 'Taken out of ${savingsPartName(s, x.partId)}');
    return InkWell(
      key: Key(carried ? 'extra-carried' : 'extra-from-savings'),
      onTap: readOnly ? null : () => openSavings(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              PixelIcon(PixelIcons.savings, size: 12, color: c.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: t.item),
                    Text(sub, style: t.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              MoneyText(x.amount, style: t.bodyAmount, plus: true, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow(this.e, {this.readOnly = false});
  final Entry e;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final cat = s.categoryById(e.categoryId);
    final income = e.kind == Kind.income;
    return InkWell(
      onTap: readOnly ? null : () => openEntryForm(context, entry: e),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              CategoryDot(cat),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(cat?.name ?? 'Unknown', style: t.item),
                    if (e.note != null)
                      Text(e.note!, style: t.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              MoneyText(e.amount,
                  style: t.bodyAmount, plus: income, color: income ? c.accent : null),
            ],
          ),
        ),
      ),
    );
  }
}
