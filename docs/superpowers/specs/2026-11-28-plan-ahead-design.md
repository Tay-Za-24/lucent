# Plan ahead: monthly plans with base amounts (design)

Date: 2026-11-28 · Target version: 0.5.0+5 · Status: draft, awaiting approval

## Why

Budgeting is planned before a month starts, not on the 1st. Today Lucent
only lets you change the current month, and changing a limit wipes every
later month. The owner wants to sit down before a month begins, set how
much each category gets and how much income to expect, and see whether it
adds up. Most of their costs are roughly fixed, so each category should
have a usual ("base") amount that every month starts from, changed only
where a month differs.

## Goals

- A **Plan screen**, opened from the Budgets tab, showing one month at a
  time, from the current month up to 12 months ahead.
- Each category (expense and income) has **one planned amount per month**:
  - expense category → that month's **limit** (the same limit Budgets and
    Home already show);
  - income category → that month's **expected income** (new).
- Each category has a **base amount**. A month without its own amount uses
  the base. Changing one month changes only that month. Changing the base
  changes every month that has no amount of its own.
- The Plan screen shows totals: expected in, planned out, and what's
  left to save (in − out), compared with the savings goal for that month.
- Base amounts are set in the existing category box (Settings), which
  today holds "Monthly limit"; income categories get the field too.

## Non-goals

- No automatic entries. The plan is only a target; the owner still adds
  every real entry by hand (explicitly chosen: "option A").
- No future-dated entries. The entry date limit stays at the end of the
  current month.
- No month switching on Home, Entries or Budgets; they stay current-month.
- No editing of past months. History stays read-only.
- No per-month savings goal. The goal keeps today's behaviour (set from
  the current month on, from Home or Settings); the Plan screen only shows
  it.
- No reminders, recurring items or notifications.

## Anti-goals (would count as failure even if it "works")

- Losing or changing any existing data on upgrade: every past, current and
  already-set limit must read the same after updating from 0.4.0.
- A plan for a future month being silently erased by an edit somewhere
  else (the bug this replaces).
- History showing a past month with different limits than it had at the
  time.

## Constraints

- Flutter app, offline, SQLite via sqflite; no new dependencies.
- Amounts are integers in minor units; the decimals setting converts
  every stored amount (`AppStore.setDecimals`), and must keep covering
  everything this adds.
- Follow the existing design guide (docs/SPEC.md §5) and widgets in
  `lib/widgets/common.dart` (MonthTitle, SectionTitle, Hairline,
  CategoryDot, MoneyText, MaxWidth).
- Database upgrade is step by step (`openLucentDb` onUpgrade), with a test
  that upgrades an older file and checks the data, like the existing
  schema 1 → 2 test in `test/goal_test.dart`.

## Approaches considered

1. **Plan screen opened from the Budgets tab** (chosen). A full screen
   with a month switcher, income and expense sections and a totals block.
   Room for income + expenses + totals; no new tab.
2. **Pop-up (dialog) from the Budgets tab.** Quick, but income, expenses
   and totals don't fit; it would scroll inside a pop-up. Suits a
   "next month's limits only" feature, not this one.
3. **A fifth bottom tab, "Plan".** Always one tap away, but a whole tab
   for something done about once a month, overlapping Budgets.

The owner picked 1.

## Data model

Today a `budgets` row means "this category's limit from `month` onwards,
until a later row replaces it", and `setLimit` deletes every later row.

New meaning: a `budgets` row has a **scope**:

- `base` — the category's base amount from `month` onwards, until a later
  base row replaces it (exactly today's meaning).
- `month` — that month only. Overrides the base for that one month.
  `amount` NULL = "nothing planned this month" even if the base has one.

The amount in effect for category C in month M:

1. the `month`-scope row for (C, M), if there is one; else
2. the latest `base`-scope row for C with month ≤ M; else
3. none.

This rule is used everywhere (Budgets, Home, History, Plan), so past
months resolve exactly as they did, and editing a base never touches
`month` rows.

Schema version 3: SQLite can't change a UNIQUE constraint in place, so
recreate `budgets` with a `scope TEXT NOT NULL DEFAULT 'base' CHECK (scope
IN ('base','month'))` column and `UNIQUE (category_id, month, scope)`,
copy every existing row in as `base`, drop the old table. Fresh installs
create the new shape directly. Income categories use the same table.

Writes:

- **Set base from month M** (category box and Budgets tab: M = current
  month; Plan dialog: M = the month being viewed): upsert the `base` row
  at M, and delete the category's `month` row for M (so the change is
  visible in the month where it was made). Empty input stores a NULL base
  row ("no amount from M on"). Other `month` rows are left alone. Past
  months keep their values because their base rows are untouched.
  `base` rows later than M are **deleted**: the latest edit wins (owner's
  decision, see below).
- **Set a month's amount** (Plan screen): upsert the `month` row for
  (category, month); empty input stores NULL ("none this month").
- **Reset a month to base**: delete that `month` row.

## Decided: the latest edit wins

Setting a base from a future month (e.g. "Rent K 500,000 from March")
creates a later base row. If the base is then changed from an earlier
month (e.g. in Settings, in November, to K 480,000), that newer decision
replaces the March change: March onward becomes K 480,000.

So this never happens silently, any dialog that sets a base shows a
warning line when it would remove a later change, e.g. "This replaces
the change to K 500,000 planned from March 2027." Month-only amounts
("this month only") are never removed by a base change, except the one
for the month the base is set from.

The existing `setLimit` call sites move to these.

## Screens

### Plan screen (new, `lib/screens/plan.dart`)

Opened from a "Plan ahead" button on the Budgets tab. Opens on **next
month**; arrows (‹ ›) move between the current month and 12 months ahead.

```
‹   Plan · December 2026   ›
Income
  ● Salary          K 1,200,000   base
Expenses
  ● Rent            K   450,000   base
  ● Groceries       K   200,000   this month
  ● Transport           —         (no amount)
──────────────────────────────────
Expected in         K 1,200,000
Planned out         K   650,000
Left to save        K   550,000
Savings goal        K   200,000  ✓   (or "K 50,000 short")
```

- Rows: active (non-archived) categories, income first, then expenses, in
  the same order as Settings. An archived category appears only if it has
  a `month` row for the shown month. Totals count exactly the rows shown,
  so the screen always adds up (builder's call, settled in review).
- Each row shows the amount in effect and a small tag: "base" or "this
  month". No amount shows "—".
- Tap a row → amount dialog for that category and month:
  - amount field (empty = nothing this month);
  - "Save for December only" (default) or "Make this the usual amount
    from December on" (set base from the viewed month);
  - "Use base (K x)" button when the month has its own amount.
- Totals: expected in = sum of income amounts in effect; planned out = sum
  of expense amounts in effect; left to save = in − out (can be negative,
  shown as a minus). Savings goal row uses the goal in effect for that
  month; a percentage goal is worked out from expected income. Hidden if
  no goal. A percentage goal with no expected income says "Needs expected
  income" (like Home's existing no-income message).

### Budgets tab

- Add the "Plan ahead" entry point near the top.
- Tapping a category keeps opening the limit dialog for the current
  month, now with the same two choices as the Plan dialog. Default is
  "from now on" (base), which matches today's wording. Saving as base also
  clears the current month's own amount, so the shown value always
  changes. It no longer wipes later months' own amounts.

### Category box (Settings, onboarding)

- The "Monthly limit" field becomes the base amount for both kinds:
  "Usual monthly limit (optional)" for expense, "Usual monthly income
  (optional)" for income. It shows and saves the base (not a month's own
  amount). Saving uses "set base".
- Settings' category list subtitle shows the base: "Usually K x a month".

### Home

- Under "In", when the current month has expected income: a caption
  "of K 1,200,000 expected". Nothing else changes.

### History

- No visible change. Past months resolve through the rule above.
- The month list includes a past month if it has entries, or any
  expense-category `budgets` row (either scope) with a non-null amount in
  that month. Upgraded data is all `base`, so the list is unchanged after
  the upgrade.

## Tests (must exist before release)

- Upgrade a schema 2 database with limits set in several months: after
  upgrade, limits for past months, the current month and a future month
  are identical to before.
- Resolution: a month's own amount beats the base; setting the base later
  doesn't change a planned month; setting the base doesn't change past
  months; "none this month" hides the base for that month only; reset
  returns to base.
- Regression: plan next month ("this month only"), then change the
  current month's limit from the Budgets tab; next month's plan is
  unchanged.
- Latest edit wins: set a base from March, then a base from the current
  month; March onward uses the newer amount, and the dialog showed the
  warning before saving.
- Decimals change converts `month`-scope and income rows too.
- Widget walkthrough: open Plan from Budgets, move to next month, set
  expected income and change one expense, check the totals and the goal
  line; the Budgets tab for the current month is unaffected.
- Existing tests keep passing (`flutter test`, `flutter analyze`).

## Release

- Version 0.5.0+5 in `pubspec.yaml` and `lib/version.dart`; README
  "What the app does" updated for planning ahead.
- APK from the GitHub Actions workflow (run on the feature branch via
  "Run workflow"), signed with CI's throwaway key, for checking.

## Left to the builder

- Exact widget structure, names of store methods and classes.
- Dialog layout details within the design guide.
- How the Plan screen is pushed (route) and its app bar.
- Whether `MonthData` gains an expected-income map or a general
  planned-amount map, as long as History/Budgets behaviour is unchanged.
