/// A month's plan: what is expected in and planned out, per category.
library;

import 'package:flutter/widgets.dart' show StringCharacters;

import 'goal.dart';
import 'models.dart';

/// One named piece of a category's planned amount.
typedef BudgetPart = ({String name, int amount});

const maxPartName = 40;

/// Why [name] is not a valid part name (null = fine).
String? partNameError(String name) {
  final n = name.trim();
  if (n.isEmpty) return 'Enter a name';
  if (n.characters.length > maxPartName) return 'Up to $maxPartName characters';
  return null;
}

/// One category's planned amount for a month. [own] = it comes from a
/// month-only row (not from the usual amount).
class PlanRow {
  PlanRow(this.category, this.amount, {required this.own, this.parts = const []});
  final Category category;
  final int? amount;
  final bool own;

  /// The split of [amount], in order. Never summed into totals.
  final List<BudgetPart> parts;
}

class MonthPlan {
  MonthPlan(
    this.month,
    this.income,
    this.expense,
    this.goal, {
    this.carriedIn,
    this.carriedFrom,
    this.carriedFinal = false,
  });
  final DateTime month;
  final List<PlanRow> income;
  final List<PlanRow> expense;
  final SavingsGoal? goal;

  /// Carried over from [carriedFrom] (the month before), when that month's
  /// leftover is set to carry over and is above zero. Until [carriedFinal]
  /// (the month before has ended) it is the leftover so far.
  final int? carriedIn;
  final DateTime? carriedFrom;
  final bool carriedFinal;

  static int _sum(List<PlanRow> rows) => rows.fold(0, (s, r) => s + (r.amount ?? 0));

  /// Expected income rows only (the base of a percentage goal).
  int get expectedIncome => _sum(income);
  int get expectedIn => expectedIncome + (carriedIn ?? 0);
  int get plannedOut => _sum(expense);
  int get leftToSave => expectedIn - plannedOut;

  /// Like the month's goal: carried-over money doesn't count towards it.
  GoalProgress? get goalProgress {
    final g = goal;
    return g == null ? null : GoalProgress(g, expectedIncome, leftToSave - (carriedIn ?? 0));
  }
}
