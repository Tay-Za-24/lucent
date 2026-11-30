/// The savings log: one pot of money, optionally split into named parts.
library;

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
