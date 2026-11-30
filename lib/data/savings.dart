/// The savings log: one pot of money, optionally split into named parts, and
/// what happens to each month's leftover. Everything here is worked out from
/// the log, the choices and the entries; nothing derived is stored.
library;

import 'models.dart';

enum MoveKind { add, take, move }

class SavingsPart {
  const SavingsPart({
    required this.id,
    required this.name,
    required this.position,
    this.archived = false,
  });
  final String id;
  final String name;
  final int position;
  final bool archived;

  factory SavingsPart.fromRow(Map<String, Object?> r) => SavingsPart(
        id: r['id'] as String,
        name: r['name'] as String,
        position: r['position'] as int,
        archived: (r['archived'] as int) == 1,
      );
}

class SavingsMove {
  const SavingsMove({
    required this.id,
    required this.date,
    required this.kind,
    required this.amount,
    this.fromPart,
    this.toPart,
    this.note,
  });
  final String id;
  final DateTime date;
  final MoveKind kind;
  final int amount;
  final String? fromPart;
  final String? toPart;
  final String? note;

  factory SavingsMove.fromRow(Map<String, Object?> r) => SavingsMove(
        id: r['id'] as String,
        date: DateTime.parse(r['date'] as String),
        kind: MoveKind.values.byName(r['kind'] as String),
        amount: r['amount'] as int,
        fromPart: r['from_part'] as String?,
        toPart: r['to_part'] as String?,
        note: r['note'] as String?,
      );
}

/// One row of the split dialog: id null = new part.
typedef SplitRow = ({String? id, String name, int amount});

/// Balance per part from the log. Key `null` = not split yet. A part that is
/// not in [activePartIds] (archived or unknown) counts under `null`.
Map<String?, int> savingsBalancesOf(Iterable<SavingsMove> moves, Set<String> activePartIds) {
  final out = <String?, int>{null: 0, for (final id in activePartIds) id: 0};
  String? key(String? id) => activePartIds.contains(id) ? id : null;
  void bump(String? id, int by) => out[key(id)] = out[key(id)]! + by;
  for (final m in moves) {
    switch (m.kind) {
      case MoveKind.add:
        bump(m.toPart, m.amount);
      case MoveKind.take:
        bump(m.fromPart, -m.amount);
      case MoveKind.move:
        bump(m.fromPart, -m.amount);
        bump(m.toPart, m.amount);
    }
  }
  return out;
}

// ---------- Month-end leftovers ----------

enum LeftoverChoice { carry, save, discard }

/// What the owner chose to do with [month]'s leftover.
class MonthChoice {
  const MonthChoice({required this.month, required this.choice, this.partId});
  final DateTime month;
  final LeftoverChoice choice;

  /// For [LeftoverChoice.save]: the part (null = not split yet).
  final String? partId;

  factory MonthChoice.fromRow(Map<String, Object?> r) {
    final k = r['month'] as String;
    return MonthChoice(
      month: DateTime(int.parse(k.substring(0, 4)), int.parse(k.substring(5, 7))),
      choice: LeftoverChoice.values.byName(r['choice'] as String),
      partId: r['part_id'] as String?,
    );
  }
}

enum ExtraKind { carried, fromSavings }

/// Money in that isn't an entry: a carry-over from the month before (dated
/// the 1st) or a take-out from savings (dated the take-out).
class ExtraIn {
  const ExtraIn({
    required this.kind,
    required this.date,
    required this.amount,
    this.fromMonth,
    this.moveId,
    this.note,
    this.partId,
  });
  final ExtraKind kind;
  final DateTime date;
  final int amount;

  /// For [ExtraKind.carried]: the month the money came from.
  final DateTime? fromMonth;

  /// For [ExtraKind.fromSavings]: the take-out row, its note and part.
  final String? moveId;
  final String? note;
  final String? partId;
}

/// [before]: the last 7 days of the month. [after]: days 1-7 of the next one.
enum CardPhase { before, after }

/// The Home card for deciding a month's leftover.
class LeftoverCard {
  const LeftoverCard({
    required this.month,
    required this.phase,
    required this.amount,
    required this.daysToGo,
    this.choice,
  });
  final DateTime month;
  final CardPhase phase;

  /// The leftover so far (before) or the final leftover (after); always > 0.
  final int amount;

  /// Days left in [month] after today (0 in the after phase).
  final int daysToGo;
  final MonthChoice? choice;
}

/// One row of the savings history.
sealed class HistoryItem {
  const HistoryItem();
  DateTime get date;

  /// What the row did to the savings total (0 for a move between parts).
  int get signedAmount;
}

class MoveItem extends HistoryItem {
  const MoveItem(this.move);
  final SavingsMove move;
  @override
  DateTime get date => move.date;
  @override
  int get signedAmount => switch (move.kind) {
        MoveKind.add => move.amount,
        MoveKind.take => -move.amount,
        MoveKind.move => 0,
      };
}

/// A settled month whose leftover was saved. Dated the 1st of the next month.
class LeftoverItem extends HistoryItem {
  const LeftoverItem({required this.month, required this.amount, this.partId});
  final DateTime month;
  final int amount;
  final String? partId;
  @override
  DateTime get date => DateTime(month.year, month.month + 1);
  @override
  int get signedAmount => amount;
}

int daysInMonth(DateTime m) => DateTime(m.year, m.month + 1, 0).day;

/// Savings balances, each month's extra money in and leftover, the history
/// and the Home card, worked out for [today].
class SavingsBook {
  SavingsBook._(this.today, this._entryTotals, this._choices);

  final DateTime today;
  final Map<String, ({int inc, int out})> _entryTotals;
  final Map<String, MonthChoice> _choices;
  final Map<String, int> _carried = {};
  final Map<String, int> _leftover = {};
  final Map<String, List<ExtraIn>> _extras = {};

  /// Balance per active part; key `null` = not split yet.
  Map<String?, int> balances = {null: 0};

  /// Newest first.
  List<HistoryItem> history = [];

  /// The card for [today], if any.
  LeftoverCard? card;

  DateTime get _current => DateTime(today.year, today.month);

  static SavingsBook compute({
    required Map<String, ({int inc, int out})> entryTotals,
    required List<SavingsMove> moves,
    required Map<String, MonthChoice> choices,
    required List<SavingsPart> parts,
    required DateTime today,
  }) {
    final day = DateTime(today.year, today.month, today.day);
    final b = SavingsBook._(day, entryTotals, choices);
    final current = b._current;

    // Take-outs are money in for the month of their date.
    final takes = <String, int>{};
    for (final m in moves.where((m) => m.kind == MoveKind.take)) {
      final k = monthKey(m.date);
      takes[k] = (takes[k] ?? 0) + m.amount;
      (b._extras[k] ??= []).add(ExtraIn(
        kind: ExtraKind.fromSavings,
        date: m.date,
        amount: m.amount,
        moveId: m.id,
        note: m.note,
        partId: m.fromPart,
      ));
    }

    // Walk months forward: a carry feeds the next month's leftover.
    var start = DateTime(current.year, current.month - 1);
    var end = current;
    for (final c in choices.values) {
      if (c.month.isBefore(start)) start = DateTime(c.month.year, c.month.month);
    }
    for (final m in moves.where((m) => m.kind == MoveKind.take)) {
      final mm = DateTime(m.date.year, m.date.month);
      if (mm.isBefore(start)) start = mm;
      if (mm.isAfter(end)) end = mm;
    }
    for (var m = start; !m.isAfter(end); m = DateTime(m.year, m.month + 1)) {
      final k = monthKey(m);
      final prev = DateTime(m.year, m.month - 1);
      final pk = monthKey(prev);
      var carried = 0;
      if (prev.isBefore(current) &&
          choices[pk]?.choice == LeftoverChoice.carry &&
          (b._leftover[pk] ?? 0) > 0) {
        carried = b._leftover[pk]!;
        (b._extras[k] ??= []).insert(
          0,
          ExtraIn(kind: ExtraKind.carried, date: m, amount: carried, fromMonth: prev),
        );
      }
      b._carried[k] = carried;
      final t = entryTotals[k];
      b._leftover[k] = (t?.inc ?? 0) + carried + (takes[k] ?? 0) - (t?.out ?? 0);
    }

    // Balances: the log, plus settled months whose leftover was saved.
    final active = {for (final p in parts) if (!p.archived) p.id};
    final bal = savingsBalancesOf(moves, active);
    final items = <HistoryItem>[for (final m in moves) MoveItem(m)];
    for (final c in choices.values) {
      if (c.choice != LeftoverChoice.save || !c.month.isBefore(current)) continue;
      final amount = b.leftover(c.month);
      if (amount <= 0) continue;
      final key = active.contains(c.partId) ? c.partId : null;
      bal[key] = bal[key]! + amount;
      items.add(LeftoverItem(month: c.month, amount: amount, partId: c.partId));
    }
    b.balances = bal;
    // Newest first; rows on the same day keep the order they came in.
    final order = {for (var i = 0; i < items.length; i++) items[i]: i};
    items.sort((x, y) {
      final d = y.date.compareTo(x.date);
      return d != 0 ? d : order[x]!.compareTo(order[y]!);
    });
    b.history = items;

    // The card: the last 7 days of this month, or days 1-7 after last month.
    final last = DateTime(current.year, current.month - 1);
    if (day.day > daysInMonth(current) - 7) {
      final left = b.leftover(current);
      if (left > 0) {
        b.card = LeftoverCard(
          month: current,
          phase: CardPhase.before,
          amount: left,
          daysToGo: daysInMonth(current) - day.day,
          choice: choices[monthKey(current)],
        );
      }
    } else if (day.day <= 7) {
      final left = b.leftover(last);
      if (left > 0) {
        b.card = LeftoverCard(
          month: last,
          phase: CardPhase.after,
          amount: left,
          daysToGo: 0,
          choice: choices[monthKey(last)],
        );
      }
    }
    return b;
  }

  /// Money in for [month] that isn't an entry: carried over, then take-outs.
  List<ExtraIn> extrasFor(DateTime month) => List.unmodifiable(_extras[monthKey(month)] ?? const []);

  /// Months (first days) that have any extra money in.
  Iterable<DateTime> get monthsWithExtras => _extras.entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => DateTime(e.value.first.date.year, e.value.first.date.month));

  /// Carried over into [month] from the month before (0 if none).
  int carriedInto(DateTime month) => _carried[monthKey(month)] ?? 0;

  /// [month]'s in minus out, counting carry-overs and take-outs. May be <= 0.
  int leftover(DateTime month) {
    final k = monthKey(month);
    final walked = _leftover[k];
    if (walked != null) return walked;
    final t = _entryTotals[k];
    return (t?.inc ?? 0) - (t?.out ?? 0);
  }

  MonthChoice? choiceFor(DateTime month) => _choices[monthKey(month)];

  /// A choice for [month] can be made once its card can show (the last 7
  /// days) and changed until 7 days after it ends.
  bool canChange(DateTime month) {
    final m = DateTime(month.year, month.month);
    final opens = DateTime(m.year, m.month, daysInMonth(m) - 6);
    final closes = DateTime(m.year, m.month + 1, 8);
    return !today.isBefore(opens) && today.isBefore(closes);
  }
}
