/// A month's plan: what is expected in and planned out, per category.
library;

import 'goal.dart';
import 'models.dart';

/// One category's planned amount for a month. [own] = it comes from a
/// month-only row (not from the usual amount).
class PlanRow {
  PlanRow(this.category, this.amount, {required this.own});
  final Category category;
  final int? amount;
  final bool own;
}

class MonthPlan {
  MonthPlan(this.month, this.income, this.expense, this.goal);
  final DateTime month;
  final List<PlanRow> income;
  final List<PlanRow> expense;
  final SavingsGoal? goal;

  static int _sum(List<PlanRow> rows) => rows.fold(0, (s, r) => s + (r.amount ?? 0));

  int get expectedIn => _sum(income);
  int get plannedOut => _sum(expense);
  int get leftToSave => expectedIn - plannedOut;

  GoalProgress? get goalProgress {
    final g = goal;
    return g == null ? null : GoalProgress(g, expectedIn, leftToSave);
  }
}
