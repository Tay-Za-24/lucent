# Plan Ahead Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the owner plan any month up to 12 months ahead: per-category planned amounts (expense limit / expected income) built on usual ("base") amounts, shown on a new Plan screen with totals against the savings goal.

**Architecture:** The `budgets` table gains a `scope` column (`base` = from that month on, `month` = that month only). One resolution rule (own month row, else latest base row ≤ month) feeds every screen. A pure `MonthPlan` class computes the Plan screen's rows and totals; one shared amount dialog is used by the Plan screen and the Budgets tab.

**Tech Stack:** Flutter 3.47.5 / Dart 3.13, sqflite (tests: sqflite_common_ffi), flutter_test. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-11-28-plan-ahead-design.md` (read it first; it is the source of truth for behaviour).

## Global Constraints

- Flutter binary: `"/Users/tayza/Personal Projects/Companion/.tools/flutter/bin/flutter"` (not on PATH). Use it for `test` and `analyze`. There is no Android SDK here; do not try to build an APK.
- Baseline before this plan: 16 tests pass, `flutter analyze` reports no issues. Both must hold after every task.
- No new packages. Amounts are `int` minor units. Use `parseAmount`, `amountToInput`, `formatMoney`, `AmountInputFormatter` from `lib/money.dart`.
- Months are first-of-month `DateTime`s; keys via `monthKey()` in `lib/data/models.dart`. "Current month" = `DateTime(now.year, now.month)`. Plan range: current month … current month + 12.
- Reuse widgets in `lib/widgets/common.dart` (`MonthTitle`, `SectionTitle`, `Hairline`, `CategoryDot`, `MoneyText`, `MaxWidth`) and colours/text from `lib/theme.dart` (`context.colors`, `context.text`).
- User-facing word for base is **"usual"** (the spec says "base" internally). Copy strings below are exact.
- Commit after each task on branch `plan-ahead`, message ending with the line `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Upgrading a real 0.4.0 database (schema 2) with limits spread over past, current and future months: every month must resolve to the same limit as before. → Task 1 test `upgrade v2 keeps every month's limit`.
2. A base edit made from the Budgets tab or Settings must never remove a "this month only" amount in another month. → Task 1 test `base change keeps other months' own amounts`; Task 2 widget test `Budgets edit keeps next month's plan`.
3. Changing decimal places after planning: month-scope and income rows convert like every other amount. → Task 1 test `decimals change converts planned amounts`.
4. Plan screen bounds: cannot go before the current month or past +12; year rollover (Dec → Jan) labels correctly. → Task 3 widget test `month switcher stays within range`.
5. Percentage goal with no expected income on the Plan screen shows "Needs expected income", not a reached goal. → Task 1 unit test `MonthPlan percent goal without income`.

---

### Task 1: Data layer (schema 3, resolution rule, store API, MonthPlan)

**Files:**
- Modify: `lib/data/db.dart` (dbVersion 3, `_createV3`/upgrade)
- Create: `lib/data/plan.dart`
- Modify: `lib/data/store.dart` (resolution in `monthData`, new methods, `pastMonths`, remove `setLimit`)
- Modify call sites of `setLimit`: `lib/screens/budgets.dart`, `lib/screens/category_editor.dart`, `test/budget_display_test.dart:21` → `setBase` (behaviour-preserving for now)
- Test: `test/plan_store_test.dart` (new). Existing `test/goal_test.dart` schema-1 upgrade test must still pass.

**Interfaces — Produces:**
- `budgets` table: `id TEXT PK, category_id TEXT NOT NULL REFERENCES categories(id), month TEXT NOT NULL, amount INTEGER, scope TEXT NOT NULL DEFAULT 'base' CHECK (scope IN ('base','month')), UNIQUE (category_id, month, scope)`. Upgrade 2→3 recreates the table and copies all rows as `base` (inside the upgrade transaction). Fresh install creates this shape directly. `const dbVersion = 3`.
- `lib/data/plan.dart`:
  - `class PlanRow { PlanRow(this.category, this.amount, {required this.own}); final Category category; final int? amount; final bool own; }` — `own` = comes from a `month` row.
  - `class MonthPlan { MonthPlan(this.month, this.income, this.expense, this.goal); final DateTime month; final List<PlanRow> income; final List<PlanRow> expense; final SavingsGoal? goal; int get expectedIn; int get plannedOut; int get leftToSave; GoalProgress? get goalProgress; }` — sums of non-null amounts of the listed rows; `leftToSave = expectedIn - plannedOut`; `goalProgress = goal == null ? null : GoalProgress(goal, expectedIn, leftToSave)`.
- `AppStore` (lib/data/store.dart):
  - `DateTime get currentMonth` — first day of the current calendar month.
  - `Future<MonthPlan> monthPlan(DateTime month)` — rows: non-archived categories of each kind in `categories` order, plus archived ones that have a `month` row for that month; amount by the resolution rule; goal = goal in effect for that month.
  - `Future<int?> baseAmount(String categoryId, DateTime month)` — latest `base` row ≤ month (null if none or NULL row).
  - `Future<({DateTime month, int? amount})?> laterBaseChange(String categoryId, DateTime from)` — earliest `base` row with month > `from`, or null.
  - `Future<void> setBase(String categoryId, int? amount, {DateTime? from})` — `from` defaults to `currentMonth`. In one transaction: delete the category's `base` rows with month > from; upsert `base` row at from; delete the category's `month` row at from. Then reload.
  - `Future<void> setMonthAmount(String categoryId, DateTime month, int? amount)` — upsert the `month` row (NULL allowed = none that month). Reload.
  - `Future<void> clearMonthAmount(String categoryId, DateTime month)` — delete that `month` row. Reload.
  - `int? get expectedIn` — current month's `MonthPlan.expectedIn`, or null when no income row has an amount. Kept in memory alongside `limits` (load it in `_loadMonth`).
  - `Map<String, int> limits` keeps its meaning (resolved amounts for the current month, all categories; only expense ones are shown by `budgetLines`).
  - `Map<String, int?> bases` — base in effect for the current month per category (for the category box and Settings list); loaded in `_loadMonth`.
  - `pastMonths()` counts a month with any `budgets` row (either scope) of an **expense** category with non-null amount.
  - `setLimit` is removed.

- [ ] **Step 1: Write failing tests in `test/plan_store_test.dart`** (plain `test`s using `AppStore.open(path: inMemoryDatabasePath)` with `databaseFactory = databaseFactoryFfiNoIsolate`; months relative to `currentMonth`, `m(n)` = current + n months):
  - `upgrade v2 keeps every month's limit`: create a schema-2 file with `openLucentDb(path: p, version: 2)`, insert expense category c1 and budget rows at m(-2)=1000, m(0)=2000, m(3)=3000 (old meaning). Open with `AppStore.open(path: p)`. Expect `monthData(m(-2)).limits['c1'] == 1000`, `m(-1) → 1000`, `m(0) → 2000`, `m(2) → 2000`, `m(3) → 3000`, `m(5) → 3000`; db version 3; with no entries, `pastMonths()` returns exactly one month, m(-2) (the only past month with a row), same as before the upgrade.
  - `own month amount beats base`: `setBase(c1, 5000)`; `setMonthAmount(c1, m(1), 4000)` → plan m(1) row amount 4000, `own == true`; m(2) amount 5000, `own == false`.
  - `none this month hides base`: `setMonthAmount(c1, m(1), null)` → m(1) amount null, own true; m(2) 5000.
  - `reset returns to base`: after the above, `clearMonthAmount(c1, m(1))` → m(1) 5000, own false.
  - `base change keeps other months' own amounts`: `setMonthAmount(c1, m(2), 4000)`; `setBase(c1, 6000)` → m(0) 6000, m(1) 6000, m(2) 4000.
  - `base from a later month, then latest edit wins`: `setBase(c1, 5000)`; `setBase(c1, 7000, from: m(4))` → m(3) 5000, m(4) 7000; `laterBaseChange(c1, m(0))` → `(month: m(4), amount: 7000)`; `setBase(c1, 4800)` → m(4) 4800 and `laterBaseChange(c1, m(0))` is null.
  - `base change clears own amount at its month`: `setMonthAmount(c1, m(0), 100)`; `setBase(c1, 200)` → `limits[c1] == 200`.
  - `past months keep their limits`: with a base row inserted directly at m(-1)=1000, `setBase(c1, 9000)` → `monthData(m(-1)).limits[c1] == 1000`.
  - `income plan and expectedIn`: income category c2, `setBase(c2, 120000)`; `expectedIn == 120000`; `monthPlan(m(1)).income.single.amount == 120000`; budgets tab `budgetLines()` contains no income category.
  - `MonthPlan totals`: expense base 45000 + 20000, income 120000, amount goal 20000 → `expectedIn 120000`, `plannedOut 65000`, `leftToSave 55000`, `goalProgress.reached` true.
  - `MonthPlan percent goal without income`: percent goal 20, no income amounts → `goalProgress.needsIncome` true, `reached` false.
  - `archived categories`: archive c1 (with base) → not in `monthPlan(m(1)).expense`; after `setMonthAmount(c1, m(1), 10)` it is listed and counted in `plannedOut`.
  - `decimals change converts planned amounts`: base 5000, month row 4000 at m(1), income base 100 → `setDecimals(2)` → 500000, 400000, 10000.
  - `pastMonths ignores income-only rows`: a past `base` row for an income category only → not listed.
- [ ] **Step 2: Run** `"$F" test test/plan_store_test.dart` → FAIL (missing members).
- [ ] **Step 3: Implement** the Interfaces above in `db.dart`, `plan.dart`, `store.dart`; switch the two `setLimit` call sites to `setBase` with the same arguments.
- [ ] **Step 4: Run** `"$F" test` → all pass (16 existing + new); `"$F" analyze` → No issues found.
- [ ] **Step 5: Commit** `Plan ahead data layer: budgets scope (schema 3), base and month amounts, MonthPlan`.

### Task 2: Shared amount dialog, Budgets tab, category box, Settings list, Home

**Files:**
- Create: `lib/screens/amount_editor.dart`
- Modify: `lib/screens/budgets.dart` (replace `_editLimit` with the shared dialog; add Plan entry point that pushes `PlanScreen` — create a placeholder `lib/screens/plan.dart` with `class PlanScreen extends StatefulWidget { const PlanScreen({super.key}); }` showing an AppBar titled `Plan`; Task 3 fills it)
- Modify: `lib/screens/category_editor.dart`, `lib/screens/settings.dart`, `lib/screens/home.dart`
- Test: modify `test/category_limit_test.dart`; create `test/plan_dialogs_test.dart`

**Interfaces:**
- Consumes (Task 1): `currentMonth`, `baseAmount`, `laterBaseChange`, `setBase`, `setMonthAmount`, `clearMonthAmount`, `bases`, `expectedIn`, `limits`.
- Produces: `Future<void> showAmountEditor(BuildContext context, {required Category category, required DateTime month, required int? amount, required bool own, required bool defaultUsual})` in `lib/screens/amount_editor.dart`.

Exact copy and behaviour of `showAmountEditor` (an `AlertDialog`):
- Title: `'${category.name} · ${DateFormat('MMMM yyyy').format(month)}'`.
- Field (key `Key('amount-field')`): label `'Limit'` for expense, `'Expected income'` for income; prefix currency like today; prefilled with `amount`; empty = none. Invalid → error `'Enter an amount greater than zero, or leave it empty'`.
- Two `RadioListTile<bool>` choices: `'Only ${MMMM yyyy}'` (key `Key('only-month')`) and `'Usual amount from ${MMMM yyyy} on'` (key `Key('usual-from')`); initial = `defaultUsual`.
- When the usual choice is selected and `laterBaseChange(category.id, month)` is non-null, show caption `'This replaces the change to ${amountText} planned from ${MMMM yyyy}.'` where `amountText` is `formatMoney(...)` or `'no amount'` for null.
- If `own` is true: a `TextButton` `'Use usual (${usualText})'` → `clearMonthAmount`; `usualText` = formatted `baseAmount(category.id, month)` or `'none'`.
- Actions: `'Cancel'`, `'Save'`. Save: usual → `setBase(id, v, from: month)`; only → `setMonthAmount(id, month, v)`.

Other screens:
- Budgets tab: below `MonthTitle`, a `ListTile` (key `Key('plan-ahead')`, leading `Icons.event_note_outlined`, title `'Plan ahead'`, subtitle `'Set next months’ limits and expected income'`, trailing chevron) that pushes `PlanScreen`. Tapping a category row opens `showAmountEditor(month: s.currentMonth, amount: line.limit, own: <current month has own row>, defaultUsual: true)`. (Expose `own` for the current month via `monthPlan`/a store getter `Set<String> ownThisMonth` — implementer's choice, keep it in the store.)
- Category box: field key stays `Key('category-limit')`, shown for both kinds. Label: expense `'Usual monthly limit (optional)'`, income `'Usual monthly income (optional)'`; hint `'None'`; helper `'From this month on. Leave empty for none.'`. Prefill from `s.bases[id]`. Save calls `setBase(id, newValue)` only if changed. When `laterBaseChange(id, currentMonth)` is non-null, show the same "This replaces the change…" caption under the field.
- Settings category list subtitle: `'Usually ${formatMoney(base)} a month'` from `s.bases`, archived still `'Archived'`.
- Home: under the In figure, when `s.expectedIn != null`, a caption `'of ${formatMoney(expectedIn)} expected'` with key `Key('expected-in')`.

- [ ] **Step 1: Update `test/category_limit_test.dart`**: `'Limit K 50,000 a month'` → `'Usually K 50,000 a month'`; `store.limits` assertions → `store.bases`; clearing expects `store.bases[rent.id]` null. Add: an income category with usual income 1,200,000 shows `'Usually K 1,200,000 a month'` and Home shows `'of K 1,200,000 expected'`.
- [ ] **Step 2: Write `test/plan_dialogs_test.dart`**:
  - `Budgets edit keeps next month's plan`: onboard; `store.setBase(food, 5000)`; `store.setMonthAmount(food, next, 3000)` (via `tester.runAsync`); on Budgets tap Food, enter `6000`, Save (usual is default) → `limits[food] == 6000` and `monthPlan(next)` Food amount 3000 own.
  - `Only this month from Budgets`: tap Food, choose `Key('only-month')`, enter `100`, Save → `limits[food] == 100`, `bases[food] == 6000` (or prior base); reopen shows `'Use usual (K 6,000)'`, tap it → `limits[food] == 6000`.
  - `warning before replacing a later change`: `setBase(food, 7000, from: currentMonth + 3)`; open the Budgets dialog → finds text starting `'This replaces the change to K 7,000 planned from '`.
  - `Plan ahead opens the Plan screen`: tap `Key('plan-ahead')` → AppBar title `'Plan'`.
- [ ] **Step 3: Run** these two test files → FAIL.
- [ ] **Step 4: Implement** as specified.
- [ ] **Step 5: Run** `"$F" test` (all) and `"$F" analyze` → pass / no issues.
- [ ] **Step 6: Commit** `Shared amount dialog; usual amounts in category box, Budgets and Settings; expected income on Home`.

### Task 3: Plan screen, version 0.5.0, README

**Files:**
- Modify: `lib/screens/plan.dart` (full screen)
- Modify: `pubspec.yaml` (`version: 0.5.0+5`), `lib/version.dart` (match), `README.md`
- Test: `test/plan_screen_test.dart`

**Interfaces:** Consumes `monthPlan`, `currentMonth`, `showAmountEditor` (with `defaultUsual: false`), `MonthPlan`/`PlanRow`, `GoalProgress`.

Screen (Scaffold, AppBar title `'Plan'`, body in `MaxWidth` + `ListView`):
- Month bar: `IconButton` tooltip `'Previous month'`, centered month text `DateFormat('MMMM yyyy')`, `IconButton` tooltip `'Next month'`. Opens on current + 1. Previous disabled at current month, next disabled at current + 12.
- `SectionTitle('Income')` then rows; `SectionTitle('Expenses')` then rows. Row: `CategoryDot`, name, trailing amount (`MoneyText`) or `'—'`, and a caption tag `'usual'` or `'this month'` (none when amount null and not own). Tap → `showAmountEditor(category, month, amount, own, defaultUsual: false)`, then reload the plan.
- Empty section: `EmptyState('No income categories yet.')` / `EmptyState('No expense categories yet.')`.
- Totals block after a `Hairline`: rows `'Expected in'`, `'Planned out'`, `'Left to save'` (negative shown with minus, as `MoneyText` does for net), and `'Savings goal'` when goal non-null with trailing status: `'Needs expected income'` if `needsIncome`, `'On track'` if `reached`, else `'${formatMoney(toGo)} short'`; value column shows the target (`formatMoney(target)`), or the goal label when it needs income.
- Reload the plan when the store notifies (listen to `StoreScope.of`), so edits show immediately.

- [ ] **Step 1: Write `test/plan_screen_test.dart`**:
  - `plan next month and see totals`: onboard (Food expense, Salary income); add Rent expense via store; set amount goal 200000 (`setGoal`). Open Budgets → Plan ahead. Expect next month's name shown. Tap Salary → enter `1200000`, choose usual, Save; tap Rent → `450000` usual; tap Food → `200000` (default only-month) Save. Expect texts `'K 1,200,000'` (Expected in), `'K 650,000'` (Planned out), `'K 550,000'` (Left to save), `'On track'`; Food row shows `'this month'`, Rent `'usual'`. Back to Budgets: current month Food has no limit (only next month was planned).
  - `month switcher stays within range`: on open, 'Previous month' enabled; tap it → current month shown and 'Previous month' disabled; tap 'Next month' 12 times → current+12 shown, 'Next month' disabled. Labels use `DateFormat('MMMM yyyy')` of computed months (covers year rollover).
  - `percent goal without income`: percent goal 20, no income → `'Needs expected income'`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** the screen; bump version in `pubspec.yaml` and `lib/version.dart`; README: add a "New in 0.5.0" line and a **Plan ahead** bullet (Plan screen from Budgets, up to 12 months ahead, usual amounts in the category box, one month's own amount, expected income, totals vs savings goal, latest change wins with a warning), update the Budgets/Settings bullets' wording ("Usual monthly limit"), add `lib/data/plan.dart`, `lib/screens/plan.dart`, `lib/screens/amount_editor.dart` to the file table, and note database version 2 → 3 in the `db.dart` row.
- [ ] **Step 4: Run** `"$F" test` and `"$F" analyze` → all pass / no issues (licenses_test checks version match).
- [ ] **Step 5: Commit** `Plan screen (up to 12 months ahead) with totals and savings goal; version 0.5.0+5; README`.
