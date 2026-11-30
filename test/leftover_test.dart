import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/data/models.dart';
import 'package:lucent/data/savings.dart';

final sep = DateTime(2026, 9);
final oct = DateTime(2026, 10);
final nov = DateTime(2026, 11);

typedef Totals = Map<String, ({int inc, int out})>;

SavingsBook book({
  Totals totals = const {},
  List<SavingsMove> moves = const [],
  List<MonthChoice> choices = const [],
  List<SavingsPart> parts = const [],
  required DateTime today,
}) =>
    SavingsBook.compute(
      entryTotals: totals,
      moves: moves,
      choices: {for (final c in choices) monthKey(c.month): c},
      parts: parts,
      today: today,
    );

MonthChoice choose(DateTime m, LeftoverChoice c, [String? part]) =>
    MonthChoice(month: m, choice: c, partId: part);

/// October with [left] left over (in 100000, out 100000 - left).
Totals octLeft(int left) => {'2026-10': (inc: 100000, out: 100000 - left)};

void main() {
  test('no card before the last week', () {
    expect(book(totals: octLeft(50000), today: DateTime(2026, 10, 24)).card, isNull);
  });

  test('before-window card counts down', () {
    final c = book(totals: octLeft(50000), today: DateTime(2026, 10, 27)).card!;
    expect(c.month, oct);
    expect(c.phase, CardPhase.before);
    expect(c.amount, 50000);
    expect(c.daysToGo, 4);
    expect(c.choice, isNull);
  });

  test('no card when nothing is left', () {
    expect(book(totals: octLeft(0), today: DateTime(2026, 10, 27)).card, isNull);
    expect(book(totals: octLeft(-1), today: DateTime(2026, 10, 27)).card, isNull);
  });

  test('locked carry follows reality', () {
    final locked = book(
      totals: octLeft(50000),
      choices: [choose(oct, LeftoverChoice.carry)],
      today: DateTime(2026, 10, 27),
    );
    expect(locked.card!.choice!.choice, LeftoverChoice.carry);
    expect(locked.carriedInto(nov), 0, reason: 'October is not settled yet');

    final b = book(
      totals: octLeft(40000),
      choices: [choose(oct, LeftoverChoice.carry)],
      today: DateTime(2026, 11, 2),
    );
    expect(b.carriedInto(nov), 40000);
    final x = b.extrasFor(nov);
    expect(x, hasLength(1));
    expect(x.single.kind, ExtraKind.carried);
    expect(x.single.date, DateTime(2026, 11, 1));
    expect(x.single.amount, 40000);
    expect(x.single.fromMonth, oct);
    expect(b.leftover(nov), 40000);
    expect(b.card!.phase, CardPhase.after);
    expect(b.card!.month, oct);
    expect(b.card!.amount, 40000);
    expect(b.card!.choice!.choice, LeftoverChoice.carry);
  });

  test('overspent locked carry gives nothing', () {
    final b = book(
      totals: octLeft(-5000),
      choices: [choose(oct, LeftoverChoice.carry)],
      today: DateTime(2026, 11, 2),
    );
    expect(b.carriedInto(nov), 0);
    expect(b.extrasFor(nov), isEmpty);
    expect(b.card, isNull);
  });

  test('after-window card uses the ended month', () {
    final b = book(
      totals: {...octLeft(30000), '2026-11': (inc: 900000, out: 0)},
      today: DateTime(2026, 11, 5),
    );
    expect(b.card!.month, oct);
    expect(b.card!.phase, CardPhase.after);
    expect(b.card!.amount, 30000);
    expect(b.card!.choice, isNull);
    expect(b.canChange(oct), isTrue);
  });

  test('auto-discard after 7 days', () {
    final b = book(totals: octLeft(30000), today: DateTime(2026, 11, 8));
    expect(b.card, isNull);
    expect(b.canChange(oct), isFalse);
    expect(b.carriedInto(nov), 0);
    expect(b.balances, {null: 0});
    expect(book(totals: octLeft(30000), today: DateTime(2026, 11, 7)).canChange(oct), isTrue);
  });

  test('a choice can only be made once the card can show', () {
    expect(book(today: DateTime(2026, 10, 24)).canChange(oct), isFalse);
    expect(book(today: DateTime(2026, 10, 25)).canChange(oct), isTrue);
    expect(book(today: DateTime(2026, 10, 25)).canChange(nov), isFalse);
  });

  test('save adds the leftover to the chosen part', () {
    const p = SavingsPart(id: 'P', name: 'Travel', position: 0);
    SavingsBook on(DateTime d) => book(
          totals: octLeft(40000),
          choices: [choose(oct, LeftoverChoice.save, 'P')],
          parts: [p],
          today: d,
        );
    final settled = on(DateTime(2026, 11, 1));
    expect(settled.balances['P'], 40000);
    expect(settled.balances[null], 0);
    final item = settled.history.whereType<LeftoverItem>().single;
    expect(item.month, oct);
    expect(item.amount, 40000);
    expect(item.signedAmount, 40000);
    expect(item.partId, 'P');
    expect(settled.leftover(nov), 0, reason: 'saving is not money in');

    final open = on(DateTime(2026, 10, 31));
    expect(open.balances['P'], 0);
    expect(open.history, isEmpty);
  });

  test('save into an archived part counts as not split yet', () {
    final b = book(
      totals: octLeft(40000),
      choices: [choose(oct, LeftoverChoice.save, 'P')],
      parts: const [SavingsPart(id: 'P', name: 'Travel', position: 0, archived: true)],
      today: DateTime(2026, 11, 1),
    );
    expect(b.balances[null], 40000);
    expect(b.balances.containsKey('P'), isFalse);
  });

  test('carry chains through months', () {
    Totals t = {
      '2026-09': (inc: 10000, out: 0),
      '2026-10': (inc: 30000, out: 0),
    };
    final carried = book(
      totals: t,
      choices: [choose(sep, LeftoverChoice.carry), choose(oct, LeftoverChoice.carry)],
      today: DateTime(2026, 11, 3),
    );
    expect(carried.carriedInto(oct), 10000);
    expect(carried.leftover(oct), 40000);
    expect(carried.carriedInto(nov), 40000);

    final discarded = book(
      totals: t,
      choices: [choose(sep, LeftoverChoice.discard), choose(oct, LeftoverChoice.carry)],
      today: DateTime(2026, 11, 3),
    );
    expect(discarded.carriedInto(nov), 30000);
  });

  test('take out is money in for its month', () {
    final take = SavingsMove(
      id: 'm1',
      date: DateTime(2026, 11, 10),
      kind: MoveKind.take,
      amount: 300000,
      fromPart: 'P',
      note: 'Trip',
    );
    final b = book(
      moves: [take],
      parts: const [SavingsPart(id: 'P', name: 'Travel', position: 0)],
      totals: {'2026-11': (inc: 0, out: 250000)},
      today: DateTime(2026, 11, 12),
    );
    final x = b.extrasFor(nov).single;
    expect(x.kind, ExtraKind.fromSavings);
    expect(x.amount, 300000);
    expect(x.date, DateTime(2026, 11, 10));
    expect(x.moveId, 'm1');
    expect(x.note, 'Trip');
    expect(x.partId, 'P');
    expect(b.leftover(nov), 50000);
    expect(b.balances['P'], -300000);
    final item = b.history.whereType<MoveItem>().single;
    expect(item.signedAmount, -300000);
  });

  test('late edit changes carried and saved amounts', () {
    Totals before = octLeft(40000);
    Totals after = {'2026-10': (inc: 100000, out: 75000)};
    SavingsBook carry(Totals t) => book(
          totals: t,
          choices: [choose(oct, LeftoverChoice.carry)],
          today: DateTime(2026, 11, 3),
        );
    SavingsBook save(Totals t) => book(
          totals: t,
          choices: [choose(oct, LeftoverChoice.save)],
          today: DateTime(2026, 11, 3),
        );
    expect(carry(before).carriedInto(nov) - carry(after).carriedInto(nov), 15000);
    expect(save(before).balances[null]! - save(after).balances[null]!, 15000);
  });

  test('skipped months', () {
    final b = book(
      totals: {
        '2026-09': (inc: 40000, out: 0),
        '2026-10': (inc: 20000, out: 0),
      },
      today: DateTime(2026, 11, 3),
    );
    expect(b.card!.month, oct);
    expect(b.card!.amount, 20000);
    expect(b.canChange(sep), isFalse);
    expect(b.carriedInto(oct), 0);
    expect(b.carriedInto(nov), 0);
    expect(b.balances, {null: 0});
  });

  test('history is newest first', () {
    final b = book(
      totals: octLeft(40000),
      choices: [choose(oct, LeftoverChoice.save)],
      moves: [
        SavingsMove(id: 'a', date: DateTime(2026, 11, 2), kind: MoveKind.add, amount: 5),
        SavingsMove(id: 'b', date: DateTime(2026, 10, 2), kind: MoveKind.add, amount: 7),
      ],
      today: DateTime(2026, 11, 3),
    );
    expect(b.history.map((h) => h.date), [
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 1),
      DateTime(2026, 10, 2),
    ]);
    expect(b.balances[null], 40012);
  });
}
