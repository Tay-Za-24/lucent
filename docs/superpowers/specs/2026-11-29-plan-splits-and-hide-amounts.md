# Lucent 0.6.0: split a category's plan, and hide amounts

Hand-off brief for a fresh session. Everything needed to build this is in
this file and the repository; you don't need the chat it came from.

- Repo: `Tay-Za-24/lucent` (GitHub). Start from `main` (at or after commit
  `062a447`, which has 0.5.0 "plan ahead").
- Work on a new branch, e.g. `plan-splits`. Don't push to `main`; the owner
  merges.
- Target version: `0.6.0+6`.

## How to work (owner's preference)

- Use the superpowers skills: writing-plans (refine the tasks below if
  needed) and then subagent-driven-development.
- **Coding is done by subagents** (`model: sonnet` implementers and
  reviewers). The main session plans, checks the diffs, and re-runs
  `flutter analyze` and `flutter test` itself after every task. At the end,
  one whole-branch review by a stronger model, then fix what it finds.
- Plain language when talking to the owner. Keep it short.

## Environment

- Flutter **3.47.5** (stable), Dart 3.13. If `flutter` isn't installed,
  install that exact version (e.g. `git clone --depth 1 --branch 3.47.5
  https://github.com/flutter/flutter.git` and put its `bin` on PATH). You
  only need it for `flutter pub get`, `flutter analyze` and `flutter test`.
  No Android SDK is needed.
- The APK is built by GitHub Actions (`.github/workflows/android.yml`). It
  runs on pushes to the branches in `on.push.branches`. Add the feature
  branch there so a push builds an APK (artifact `Lucent-android-unsigned`).
  While there, remove `plan-ahead` from that list, since it's merged.
- Tests use `sqflite_common_ffi`. The in-memory database is shared between
  tests, so `test/helpers.dart` `openApp` deletes it first. Tests that
  reopen a database use temp files. Follow the existing patterns.

## The app in brief (what matters here)

- Offline Flutter budgeting app on SQLite (sqflite). One `AppStore`
  (`lib/data/store.dart`, a ChangeNotifier) behind `StoreScope`. Amounts
  are `int` minor units. Totals are always computed, never stored.
- Settings are key/value rows in the `settings` table: `_loadSettings` and
  `_setSetting` in the store.
- `setDecimals` converts every stored amount in one transaction. **Any new
  amount column must be added there.**
- DB schema version is `dbVersion` in `lib/data/db.dart`, currently **3**.
  Upgrades go step by step in `onUpgrade`. Fresh installs build the latest
  shape in `onCreate`. Every upgrade has a test that opens an older file and
  checks the data (see `test/plan_store_test.dart`, `test/goal_test.dart`).
- **Planned amounts (from 0.5.0).** `budgets` rows have
  `scope` = `base` (the usual amount from `month` on) or `month` (that
  month only, NULL amount = none that month), with
  `UNIQUE(category_id, month, scope)`.
  - Amount in effect for category C in month M: the `month` row (C, M) if
    any, else the latest `base` row with month ≤ M, else none.
  - Writes: `setBase(id, amount, {from})` deletes later base rows, upserts
    the base at `from`, and deletes the month row at `from`.
    `setMonthAmount` upserts a month row. `clearMonthAmount` deletes it.
- `lib/data/plan.dart`: `PlanRow{category, amount, own}`, and `MonthPlan`
  with `expectedIn`, `plannedOut`, `leftToSave` and `goalProgress`.
  `AppStore.monthPlan(m)` builds it from `_resolve(key)`.
- `lib/screens/amount_editor.dart`: `showAmountEditor(...)` is the one
  dialog for a category's amount in a month. It has the amount field
  (`Key('amount-field')`), the radios "Only <Month>" (`Key('only-month')`)
  and "Usual amount from <Month> on" (`Key('usual-from')`), a warning when
  it would replace later usual changes, and a "Use usual (…)" button. It's
  used by the Plan screen (`defaultUsual: false`) and the Budgets tab
  (`defaultUsual: true`).
- `lib/screens/plan.dart`: the Plan screen covers the current month to 12
  months ahead. It has Income and Expenses sections, one row per category
  (amount plus a "usual" / "this month" tag), then the totals and the
  savings goal line.
- **Where amounts appear.**
  - Most amounts go through `MoneyText` in `lib/widgets/common.dart`.
  - Others are built with `formatMoney` in: `home.dart` ("of K x
    expected"), `budgets.dart` ("K x of K y spent"), `plan.dart`,
    `settings.dart` ("Usually K x a month", goal label), `common.dart`
    (budget lines, `goalLabel`, goal caption), `budget_ring.dart`, and
    `amount_editor.dart`.
  - Percentages appear in `budget_ring.dart` (spent %) and in
    `common.dart` ("x% of income").
- Home (`lib/screens/home.dart`) has no app bar. It starts with
  `MonthTitle()`, then Net (big), In and Out, then budgets.
- Design guide: `docs/SPEC.md` §5. Reuse the widgets in
  `lib/widgets/common.dart` (MonthTitle, SectionTitle, Hairline,
  CategoryDot, MoneyText, MaxWidth, EmptyState).

---

## Feature 1: split a category's planned amount into parts

### Why

The owner plans, for example, K 200,000 for "Personal use" and wants to
write down where it's meant to go: Books K 50,000, Snacks K 80,000, and so
on. Today a category has only one number.

### Decided with the owner

- **Planning only ("option 1").** Parts are a breakdown inside the plan.
  Entries are still logged against the category, and Budgets, Home and
  History still track the category as a whole. There are no
  sub-categories, the entry form doesn't change, and there's no spending
  per part.
- The category's amount stays what the owner sets. Parts don't change it
  and don't change any totals.
- Parts follow the same choice as the amount. With "Only <Month>" they
  apply to that month only. With "Usual amount from <Month> on" they carry
  forward with the usual amount, so they don't have to be retyped every
  month.
- Works for income categories too (e.g. Salary plus Freelance).

### What the owner sees

Amount dialog (Plan screen and Budgets tab), under the amount field:

```
Personal use · December 2026
  Limit                 K 200,000
  Split
    Books               K 50,000     ✕
    Snacks              K 80,000     ✕
    + Add a part
    Not split yet       K 70,000        (or "Over by K 10,000")
  ( ) Only December 2026
  (•) Usual amount from December 2026 on
                               Cancel  Save
```

- Each part is a name field and an amount field, with a remove button.
- "+ Add a part" adds an empty row (`Key('add-part')`).
- The remainder line (`Key('split-remainder')`) updates as you type: "Not
  split yet K x", "Fully split", or "Over by K x" (use the design guide's
  caution colour). Being over is allowed; it's only a note.
- When the amount field is empty, the Split section is hidden and saving
  drops the parts (there's nothing to split).
- The dialog opens pre-filled with the parts in effect for that month.

Plan screen rows: a category with parts shows them in small caption text
under its name, e.g. "Books K 50,000 · Snacks K 80,000". Show at most 3,
then "+2 more".

### Data model (schema v4)

New table, created by the v3→v4 upgrade and by `onCreate`:

```sql
CREATE TABLE budget_parts (
  id TEXT PRIMARY KEY,
  budget_id TEXT NOT NULL REFERENCES budgets(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  amount INTEGER NOT NULL CHECK (amount > 0),
  position INTEGER NOT NULL
)
```

- Parts belong to the `budgets` row the amount comes from, so the existing
  rule (month row, else latest base, else none) also picks the parts. No
  separate resolution logic.
- `openLucentDb` turns on `PRAGMA foreign_keys = ON` in `onConfigure`, so
  `ON DELETE CASCADE` removes parts whenever a `budgets` row is deleted.
  That covers `setBase` (later base rows and the month row at `from`),
  `clearMonthAmount`, and `deleteCategory`. Without the cascade those
  deletes would fail on the foreign key.
- `_upsert` updates rows in place, so a row's id and parts survive an
  amount change. Replacing parts means deleting that row's parts and
  inserting the new ones, in the same transaction.
- `onCreate` today runs `_createV1`, then `_createV2`, then drops `budgets`
  and runs `_createBudgetsV3`. Add `if (v >= 4)` to create
  `budget_parts`, and `if (from < 4 && to >= 4)` in `onUpgrade`. Set
  `dbVersion = 4`.
- `setDecimals` converts `budget_parts.amount` too, keeping it at least 1
  (like entries).

### Store API (names are the builder's call; behaviour is not)

- `PlanRow` gains `parts` (an ordered list of `(name, amount)`).
  `monthPlan` fills it from the resolved row.
- A way to read the parts in effect for (category, month), for the dialog.
- `setBase(id, amount, {from, parts})`:
  - `parts == null` means keep the split currently in effect for `from`,
    copied onto the new base row. This keeps the category box in Settings
    and old callers from wiping a split.
  - An empty list clears the split.
  - `amount == null` always stores no parts.
- `setMonthAmount(id, month, amount, {parts})`: the same `null` = keep in
  effect / list = replace rule.
- Name rules: names are trimmed and may not be empty, up to 40 characters.
  A part needs an amount > 0. The dialog shows an error on the bad row
  rather than saving.

### Dialog save rules (keep 0.5.0's behaviour)

- The existing guard skips a write when "Only <Month>" is chosen, the month
  has no own amount, and the amount is unchanged. That stops a usual amount
  from silently becoming a month-only one. Extend the guard: skip only if
  the **parts are also unchanged**. Otherwise write a month row with the
  amount and the parts.
- "Use usual (…)" still just clears the month row (and its parts).
- The later-change warning is unchanged.

### Tests

- Upgrade a v3 file with base and month rows. After the upgrade, every
  amount resolves the same and `budget_parts` exists and is empty.
- Parts from a usual amount show in later months. A month's own parts beat
  the usual ones. "Use usual" brings the usual parts back.
- `setBase` with `parts: null` keeps the split. With `[]` it clears it.
  Later base rows' parts are deleted with them, and no orphan
  `budget_parts` rows are left (check with a raw query). Deleting an
  unused category that has a split works.
- An unchanged amount with changed parts under "Only <Month>" saves a month
  row. Unchanged amount and parts saves nothing.
- Decimals 0→2→0 converts part amounts.
- Widget tests:
  - Open Plan, go to next month, tap an expense category, add two parts,
    check the remainder text, save. The row shows the parts caption and
    the totals are unchanged.
  - Over-split shows "Over by".

---

## Feature 2: hide amounts

### Why

The owner wants to open the app around other people without showing their
money.

### Decided with the owner

- An eye button at the top of **Home** toggles it.
- When hidden, **every amount in the app** is masked: Home, Entries,
  Budgets, History, Plan and Settings captions. Percentages of money are
  masked too.
- Rings and bars stay visible, since they only show proportions.
- Text fields being typed in are **not** masked, so adding entries and
  editing amounts still works. A dialog's pre-filled field shows its value,
  because the owner opened it on purpose.
- The setting is remembered after the app closes, until the owner taps the
  eye again.

### How (builder's call within this)

- Store: `bool hideAmounts`, loaded from the settings key `hide_amounts`
  (`'1'` or `'0'`, default shown), and `setHideAmounts(bool)`, which saves
  and notifies.
- Home: put the `MonthTitle` in a row with an `IconButton` on the right
  (`Key('toggle-amounts')`). Use `Icons.visibility_outlined` when shown and
  `Icons.visibility_off_outlined` when hidden. Tooltip "Hide amounts" or
  "Show amounts".
- Mask text: the currency symbol plus `•••••`, e.g. `K •••••`, with no sign
  and no digits. Percentages become `••%`. Screen-reader label: "Amount
  hidden".
- **One place does the masking.**
  - `MoneyText` checks `s.hideAmounts`.
  - Add one helper in `common.dart`, e.g. `String shownMoney(AppStore s,
    int minor, {bool plus = false})`, and use it everywhere the screens and
    widgets now call `formatMoney` for display. That covers every file in
    the list above, `goalLabel`, and the goal caption.
  - Leave `formatMoney` itself alone, since tests and inputs use it.
  - The onboarding sample amount can stay as it is.
- `big` MoneyText (Net on Home) must still fit with the mask. The existing
  `FittedBox` handles this.

### Tests

- Tap the eye on Home. Net, In and Out show the mask. Go to Budgets, Plan
  and Entries: no digits from amounts appear (find text containing the
  known amounts and expect none). The rings and bars are still there.
- Reopen the store from the same file and it's still hidden. Tap again and
  the amounts are back.
- While hidden, open the entry form and type an amount. The field shows
  the typed digits.

---

## Release checklist

- `pubspec.yaml` set to `0.6.0+6`, and `lib/version.dart` set to `'0.6.0'`.
- README "What the app does": one line each for splitting a plan and
  hiding amounts.
- `flutter analyze` is clean and `flutter test` passes (45 tests today, plus
  the new ones).
- In the CI trigger, the feature branch is added and `plan-ahead` removed.
  Push, wait for the "Android build" run to go green, and give the owner
  the run link. The APK is the `Lucent-android-unsigned` artifact.
- Tell the owner that this APK is signed with CI's throwaway key, like the
  0.5.0 test build. It installs like the last test APK did. It can't update
  a copy signed with a different key without uninstalling, and
  uninstalling erases the app's data.

## Non-goals

- Sub-categories, picking a part when adding an entry, or tracking spending
  per part.
- Parts changing a category's amount or any totals.
- Hiding numbers inside text fields, or a lock or PIN.
- A hide button anywhere other than Home.
