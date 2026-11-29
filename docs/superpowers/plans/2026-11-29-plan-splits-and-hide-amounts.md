# Plan Splits and Hide Amounts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Lucent 0.6.0: a category's planned amount can carry a planning-only split into named parts, and an eye button on Home masks every amount in the app.

**Architecture:** A new `budget_parts` table (schema v4) hangs parts off the `budgets` row the amount comes from, so the existing resolution rule (month row, else latest base row) picks parts too; `ON DELETE CASCADE` cleans them up. The shared amount dialog edits parts; the Plan screen shows them as a caption. Hiding is one store flag read by `MoneyText` and by two helpers in `common.dart` that replace every display call of `formatMoney`.

**Tech Stack:** Flutter 3.47.5 / Dart 3.13, sqflite (tests: sqflite_common_ffi), flutter_test. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-11-29-plan-splits-and-hide-amounts.md` (read it first; it is the source of truth for behaviour and copy).

## Global Constraints

- Flutter is at `/home/user/sdk/flutter/bin` — run `export PATH=/home/user/sdk/flutter/bin:$PATH` first. No Android SDK; never build an APK locally.
- Baseline: 45 tests pass, `flutter analyze` reports no issues. Both must hold after every task.
- No new packages. Amounts are `int` minor units. Use `parseAmount`, `amountToInput`, `AmountInputFormatter` from `lib/money.dart`. Do not change `formatMoney`.
- Months are first-of-month `DateTime`s; keys via `monthKey()`.
- Tests: in-memory DB via `openApp` in `test/helpers.dart`; tests that reopen a DB use temp files (pattern: `_open()` in `test/plan_store_test.dart`).
- Copy strings are exact as written in this plan and the spec.
- Branch `claude/affectionate-gauss-ssrwjs`. Commit after each task; message ends with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01YJwrmcb3iwzAqn5m2vRcpW
  ```

## Review Focus

1. A part row added with "+ Add a part" and left completely blank, then Save: expected to be ignored, not an error. → Task 2 test `blank part row is ignored`.
2. Emptying the amount field of a split category and saving: the split is dropped, the amount becomes none, nothing orphaned. → Task 1 test `no amount stores no parts`; Task 2 test `empty amount hides split and drops it`.
3. Decimals 2→0 where a part rounds to 0 (e.g. 0.40): it must stay at least 1, not violate `CHECK (amount > 0)` and abort the conversion. → Task 1 test `decimals change converts part amounts` (includes a 40-minor part).
4. Hidden amounts with a negative Net or an empty currency symbol: no minus sign leaks, and no stray leading space. → Task 3 test `mask text`.
5. Parts come back in the order they were entered (dialog pre-fill and Plan caption), even after an amount-only edit updates the row in place. → Task 1 test `parts keep their order and survive an amount change`.

---

### Task 1: Data layer — schema v4, parts in the store

**Files:**
- Modify: `lib/data/db.dart` (`dbVersion = 4`, `_createPartsV4`, onCreate/onUpgrade)
- Modify: `lib/data/plan.dart` (`BudgetPart`, `partNameError`, `PlanRow.parts`)
- Modify: `lib/data/store.dart` (`_resolve` row ids, `monthPlan` parts, `partsFor`, `setBase`/`setMonthAmount` `parts`, `setDecimals`)
- Test: `test/plan_parts_test.dart` (new)

**Interfaces — Produces:**
- Table exactly as in the spec (`budget_parts`, `ON DELETE CASCADE`). onCreate: `if (v >= 4) await _createPartsV4(db);` onUpgrade: `if (from < 4 && to >= 4) await _createPartsV4(db);`. Update the version comment block.
- `lib/data/plan.dart`:
  - `typedef BudgetPart = ({String name, int amount});` (records give value equality; compare lists with `listEquals` from `package:flutter/foundation.dart`).
  - `const maxPartName = 40;`
  - `String? partNameError(String name)` — on the trimmed name: empty → `'Enter a name'`; longer than 40 → `'Up to 40 characters'`; else null.
  - `PlanRow(this.category, this.amount, {required this.own, this.parts = const []})`, `final List<BudgetPart> parts;` (ordered by `position`). Totals unchanged (parts never summed).
- `AppStore`:
  - `Future<List<BudgetPart>> partsFor(String categoryId, DateTime month)` — parts of the resolved row (month row if any, else latest base ≤ month), ordered by position; `[]` if none.
  - `monthPlan` fills `PlanRow.parts` with one query for all resolved row ids (not one per category).
  - `Future<void> setBase(String categoryId, int? amount, {DateTime? from, List<BudgetPart>? parts})`
  - `Future<void> setMonthAmount(String categoryId, DateTime month, int? amount, {List<BudgetPart>? parts})`
  - Rules for both: `amount == null` → the row has no parts. Else `parts == null` → the parts in effect for that month **before** the write (read inside the transaction, before any delete) are written onto the target row; a list → those parts, trimmed, replace the target row's parts. Replacing = delete the row's parts then insert with `position` 0..n-1, in the same transaction as the amount write. `setMonthAmount` becomes a transaction too.
  - Invalid part (`partNameError` non-null, or amount ≤ 0) → throw `ArgumentError` before writing anything.
  - `_upsert` must return the row id (existing or new) so parts can be attached.
  - `setDecimals` also runs `UPDATE budget_parts SET amount = MAX(1, $sqlAmount)`.
  - `deleteCategory` needs no change (cascade); the test proves it.

- [ ] **Step 1: Write the failing tests** in `test/plan_parts_test.dart` (copy `_open()`/`m(n)`/`expenseCat` helpers from `test/plan_store_test.dart`). `const books = (name: 'Books', amount: 50000); const snacks = (name: 'Snacks', amount: 80000);`
  - `upgrade v3 keeps amounts and adds an empty parts table`: create a v3 file with `openLucentDb(path: p, version: 3)`, insert a category, base rows at m(-1)=1000 and m(2)=3000 and a month row at m(1)=500; close; `AppStore.open(path: p)`; `monthData(m(n)).limits['c1']` for n = -1,0,1,2,4 equals 1000,1000,500,3000,3000; `db.getVersion()` is 4; `SELECT COUNT(*) FROM budget_parts` is 0.
  - `usual parts show in later months`: `setBase(c, 200000, parts: [books, snacks])`; `(await row(c, 3)).parts` equals `[books, snacks]`; `partsFor(c, m(3))` same.
  - `month parts beat usual, use usual brings them back`: after the above, `setMonthAmount(c, m(1), 150000, parts: [snacks])` → m(1) parts `[snacks]`, m(2) `[books, snacks]`; `clearMonthAmount(c, m(1))` → m(1) `[books, snacks]`.
  - `setBase parts null keeps the split, empty list clears it`: `setBase(c, 200000, parts: [books])`; `setBase(c, 250000)` → parts `[books]`, amount 250000; `setBase(c, 250000, parts: [])` → `[]`.
  - `setMonthAmount parts null copies the split in effect`: base with `[books]`; `setMonthAmount(c, m(1), 9000)` → m(1) parts `[books]`, `own` true.
  - `no amount stores no parts`: `setBase(c, null, parts: [books])` → `partsFor` `[]`, raw count 0.
  - `later base rows take their parts with them`: `setBase(c, 1000, parts: [books])`; `setBase(c, 2000, from: m(3), parts: [snacks])`; `setMonthAmount(c, m(0), 500, parts: [snacks])`; `setBase(c, 900, parts: [books])` → raw `SELECT COUNT(*) FROM budget_parts p LEFT JOIN budgets b ON b.id = p.budget_id WHERE b.id IS NULL` is 0, total count is 1, m(5) parts `[books]`.
  - `deleting an unused category with a split works`: `deleteCategory` returns true; raw count 0.
  - `parts keep their order and survive an amount change`: parts `[snacks, books]` at m(0) via setBase; `setBase(c, 300000)` (same from) → still `[snacks, books]`.
  - `invalid parts are rejected`: `setBase(c, 100, parts: [(name: '  ', amount: 5)])`, a 41-char name, and `amount: 0` each `throwsArgumentError`; nothing written (`partsFor` `[]`, amount unchanged). Names are stored trimmed: `(name: ' Books ', amount: 1)` reads back as `'Books'`.
  - `decimals change converts part amounts`: setBase with parts `[(name: 'A', amount: 50000), (name: 'B', amount: 40)]`; `setDecimals(2)` → `[5000000, 4000]`; `setDecimals(0)` → `[50000, 40]`; then setBase parts `[(name: 'C', amount: 40)]` with decimals 2, `setDecimals(0)` → C is 1.
  - `partNameError`: `''`→`'Enter a name'`, 41 chars→`'Up to 40 characters'`, `' Books '`→null.
  - Raw queries: open the same file with `openLucentDb(path: p)` like the existing upgrade test, or expose nothing new — use a second connection.

- [ ] **Step 2: Run and see them fail**
  Run: `flutter test test/plan_parts_test.dart` — Expected: compile errors / failures (no `parts`, no `budget_parts`).

- [ ] **Step 3: Implement** db.dart, plan.dart, store.dart per Interfaces. `_resolve` additionally returns the resolved row id per category (own row beats base row; a NULL-amount row still resolves, and has no parts).

- [ ] **Step 4: Run**
  Run: `flutter test test/plan_parts_test.dart && flutter test && flutter analyze` — Expected: all pass, 45 + new tests, no issues.

- [ ] **Step 5: Commit** `git add lib/data test/plan_parts_test.dart && git commit -m "Plan splits data layer: budget_parts (schema 4), parts in plan and store"` (with the trailer lines).

---

### Task 2: Split in the amount dialog, parts caption on the Plan screen

**Files:**
- Modify: `lib/screens/amount_editor.dart`
- Modify: `lib/screens/plan.dart` (row subtitle)
- Test: `test/plan_split_dialog_test.dart` (new)

**Interfaces — Consumes:** `BudgetPart`, `partNameError`, `maxPartName`, `PlanRow.parts`, `AppStore.partsFor`, `setBase(..., parts:)`, `setMonthAmount(..., parts:)` from Task 1.

**Dialog behaviour (exact):**
- Load `initialParts = await s.partsFor(category.id, month)` with the other pre-dialog awaits; pre-fill one row per part (name text, amount via `amountToInput`).
- Under the amount field, only while the amount field parses to a value (`parseAmount(ctl.text, s.decimals) != null`): a `Text('Split', style: ctx.text.label)`, then each part row: `Row` of name `TextField` (`Key('part-name-$i')`, label `'Name'`, `LengthLimitingTextInputFormatter(maxPartName)`), amount `TextField` (`Key('part-amount-$i')`, width 120, `AmountInputFormatter`, currency prefix like the main field), `IconButton` (`Key('remove-part-$i')`, `Icons.close`, tooltip `'Remove part'`). Then `TextButton.icon` `Key('add-part')` label `'Add a part'` with `Icons.add`. Then `Text` `Key('split-remainder')` (caption style), shown only when at least one part row exists:
  - total = sum of parseable part amounts; rest = amount − total.
  - rest > 0 → `'Not split yet ${shownMoney(s, rest)}'`; rest == 0 → `'Fully split'`; rest < 0 → `'Over by ${shownMoney(s, -rest)}'` in `ctx.colors.caution`.
  - Updates on every keystroke in any field.
  - (`shownMoney` arrives in Task 3; in this task use `formatMoney(v, s.currency, s.decimals)` for every text that Task 3 will switch.)
- Save, with amount v:
  - Build parts from rows: skip rows whose name and amount are both blank. For each other row: name error from `partNameError`, amount error `'Enter an amount'` if `parseAmount` is null. Any error → show it as `errorText` on that field, don't save.
  - v == null → parts = `[]` (Split hidden; rows are ignored and not validated).
  - Guard (spec): `if (!usual && !own && v == amount && listEquals(parts, initialParts))` → close without writing.
  - usual → `setBase(category.id, v, from: month, parts: parts)`; else `setMonthAmount(category.id, month, v, parts: parts)`. Always pass the explicit list from the dialog.
- "Use usual (…)" and the later-change note: unchanged.
- Dispose part controllers when the dialog closes.

**Plan row:** `ListTile.subtitle` when `r.parts.isNotEmpty`: first 3 parts as `'${p.name} ${money}'` joined by `' · '`, plus `' · +${n - 3} more'` when n > 3, caption style, `maxLines: 2`, ellipsis. Money via `formatMoney` now (Task 3 switches it).

- [ ] **Step 1: Write the failing widget tests** in `test/plan_split_dialog_test.dart` (use `openApp`, `onboard`, `openPlan` pattern and `textOf` from `test/plan_screen_test.dart` — copy the helpers, don't import the test file):
  - `split Food next month`: openPlan (shows next month); tap `'Food'`; enter `'200000'` in `amount-field`; tap `add-part`; enter `'Books'`/`'50000'` in `part-name-0`/`part-amount-0`; tap `add-part`; enter `'Snacks'`/`'80000'` in row 1; `pump`; `find.text('Not split yet K 70,000')` findsOneWidget; Save. `find.text('Books K 50,000 · Snacks K 80,000')` findsOneWidget; `textOf(tester, 'plan-planned-out')` is `'K 200,000'`; `store.monthPlan(next)` Food row `own` true and parts `[(name:'Books',amount:50000),(name:'Snacks',amount:80000)]`.
  - `over-split shows Over by`: amount `'100'`, parts `'A'`/`'80'`, `'B'`/`'50'` → `find.text('Over by K 30')`; then change B to `'20'` → `'Fully split'`.
  - `dialog opens with the parts in effect`: `setBase(food, 200000, parts: [books])` via runAsync; openPlan; tap Food; `part-name-0` field text is `'Books'`, `part-amount-0` is `'50000'`.
  - `unchanged amount, changed parts under Only month saves a month row`: base 200000 with `[books]`; openPlan; tap Food; change `part-amount-0` to `'60000'`; Save → next month row own true, parts `[(name:'Books',amount:60000)]`; current month `partsFor` still `[books]`.
  - `unchanged amount and parts saves nothing`: same setup; tap Food; Save → next month row own false.
  - `blank part row is ignored`: amount `'1000'`; tap add-part; Save → no error shown, dialog closed, parts `[]`.
  - `bad part row shows an error`: amount `'1000'`; add-part; name `'Books'`, amount empty; Save → `find.text('Enter an amount')` findsOneWidget and dialog still open.
  - `empty amount hides split and drops it`: base 200000 with `[books]`; openPlan; tap Food; choose `usual-from`; clear amount-field; `find.byKey(Key('add-part'))` findsNothing; Save → `partsFor(food, next)` `[]`, amount null.
  - `caption shows at most 3 parts`: setBase with 5 parts `P1..P5` amounts 1..5; openPlan → `find.text('P1 K 1 · P2 K 2 · P3 K 3 · +2 more')`.

- [ ] **Step 2: Run and see them fail** — `flutter test test/plan_split_dialog_test.dart`: failures (no `add-part`).

- [ ] **Step 3: Implement** per the behaviour above.

- [ ] **Step 4: Run** `flutter test && flutter analyze` — all pass (existing `test/plan_dialogs_test.dart` included), no issues.

- [ ] **Step 5: Commit** `git commit -m "Split a category's plan into parts in the amount dialog; parts caption on Plan"` (with trailer).

---

### Task 3: Hide amounts

**Files:**
- Modify: `lib/data/store.dart` (`hideAmounts`, `setHideAmounts`)
- Modify: `lib/widgets/common.dart` (`hiddenAmount`, `shownMoney`, `shownPercent`, `MoneyText`, `BudgetRow`, `goalLabel`, `GoalRow`)
- Modify: `lib/screens/home.dart` (eye button, expected caption), `lib/screens/budgets.dart`, `lib/screens/plan.dart`, `lib/screens/settings.dart`, `lib/screens/amount_editor.dart`, `lib/widgets/budget_ring.dart`
- Test: `test/hide_amounts_test.dart` (new)

**Interfaces — Produces:**
- `AppStore.hideAmounts` (`bool`, default false), loaded from key `hide_amounts` (`'1'` = hidden); `Future<void> setHideAmounts(bool v)` saves `'1'`/`'0'` and notifies.
- `common.dart`:
  - `const hiddenAmount = '•••••';` (`•••••`)
  - `String shownMoney(AppStore s, int minor, {bool plus = false})` — not hidden: `formatMoney(minor, s.currency, s.decimals, plus: plus)`; hidden: `s.currency.isEmpty ? hiddenAmount : '${s.currency} $hiddenAmount'` (no sign).
  - `String shownPercent(AppStore s, int percent)` — `'$percent%'` or `'••%'`.
  - `String goalLabel(AppStore s, SavingsGoal g)` (signature change; callers in settings.dart, plan.dart, common.dart) — `'${shownMoney(s, g.value)} a month'` or `'${shownPercent(s, g.value)} of income'`.
  - `MoneyText` when hidden: same symbol span rules (big/small), then `hiddenAmount`; no sign; `semanticsLabel: 'Amount hidden'`.
- Every display use of `formatMoney` / `'…%'` in the files listed goes through `shownMoney` / `shownPercent`, including the Task 2 dialog texts (remainder, "Use usual (…)", later-change note) and the Plan parts caption, the ring's `Semantics` label, GoalRow caption's `'x% of income'`. Text field contents and the onboarding sample stay as they are.
- Home: replace `const MonthTitle()` with `Row(children: [const Expanded(child: MonthTitle()), Padding(padding: EdgeInsets.only(top: 12, right: 8), child: IconButton(key: Key('toggle-amounts'), …))])`; icon `Icons.visibility_outlined` + tooltip `'Hide amounts'` when shown, `Icons.visibility_off_outlined` + `'Show amounts'` when hidden; onPressed `s.setHideAmounts(!s.hideAmounts)`.

- [ ] **Step 1: Write the failing tests** in `test/hide_amounts_test.dart`:
  - `mask text` (unit, temp-file store): `setHideAmounts(true)`; `shownMoney(s, -5000)` is `'K •••••'`; `shownMoney(s, 5000, plus: true)` is `'K •••••'`; `shownPercent(s, 37)` is `'••%'`; `setCurrency('')` → `shownMoney(s, 1)` is `'•••••'`; `setHideAmounts(false)` → `shownMoney(s, 5000)` is `'K 5,000'`.
  - `remembered after reopening` (unit, temp file): open, `setHideAmounts(true)`, `AppStore.open(path: same)` → `hideAmounts` true; `setHideAmounts(false)`, reopen → false.
  - `eye on Home hides every amount` (widget): `openApp`, `onboard`; runAsync: `saveEntry` expense 12345 Food today, income 987654 Salary today, `setBase(food, 50000, parts: [(name: 'Books', amount: 20000)])`, `setBase(food, 30000, from: next month)`, `setGoal(SavingsGoal(GoalKind.percent, 37))`; pump. Tap `toggle-amounts`. Expect `find.text('K •••••', findRichText: true)` findsWidgets and `find.byTooltip('Show amounts')` findsOneWidget. Then on Home, Entries, Budgets (bars), Budgets (after `setBudgetDisplay(BudgetDisplay.ring)`), Plan (via `plan-ahead`), and Settings: for each of `'12,345'`, `'987,654'`, `'975,309'`, `'50,000'`, `'20,000'`, `'30,000'`, `'37%'` → `find.textContaining(s, findRichText: true)` findsNothing. `find.byType(BudgetBar)` findsWidgets on Home; `find.byType(BudgetRing)` findsOneWidget on Budgets ring. Back on Home, tap `toggle-amounts` → `find.textContaining('975,309', findRichText: true)` findsWidgets.
  - `typing still shows digits while hidden`: hidden; tap `find.byTooltip('Add entry')`; `enterText(find.byType(TextField).first, '4321')` → `find.text('4321')` findsOneWidget.

- [ ] **Step 2: Run and see them fail** — `flutter test test/hide_amounts_test.dart`.

- [ ] **Step 3: Implement** per Interfaces. Afterwards `grep -rn "formatMoney" lib` must show only `lib/money.dart`, `shownMoney` itself, `MoneyText`'s unhidden label, and `onboarding.dart`.

- [ ] **Step 4: Run** `flutter test && flutter analyze` — all pass, no issues.

- [ ] **Step 5: Commit** `git commit -m "Hide amounts: eye button on Home masks every amount and money percentage"` (with trailer).

---

### Task 4: Release 0.6.0

**Files:**
- Modify: `pubspec.yaml` (`version: 0.6.0+6`), `lib/version.dart` (`'0.6.0'`)
- Modify: `README.md` ("What the app does": one line for splitting a plan into parts, one for hiding amounts; match the existing style)
- Modify: `.github/workflows/android.yml` (`branches: [main, macos, claude/affectionate-gauss-ssrwjs]` — `plan-ahead` removed)

- [ ] **Step 1:** Make the edits. Check any test asserting the version string still passes (`grep -rn "0.5.0" lib test README.md`).
- [ ] **Step 2:** `flutter analyze && flutter test` — no issues, all pass.
- [ ] **Step 3: Commit** `git commit -m "Version 0.6.0+6; README; CI builds this branch"` (with trailer).
- [ ] **Step 4 (main session):** whole-branch review on the strongest model, fix findings, push, wait for the "Android build" run, give the owner the run link and the signing note from the spec's release checklist.
