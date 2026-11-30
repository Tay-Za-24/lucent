# Lucent 0.8.0: savings and month-end leftovers

## Why

The owner has just started using Lucent, but already has money saved. Today the app has no savings total, only "Saved" for the month (money in minus money out) measured against the monthly goal. Nothing carries from one month to the next.

The owner wants three things:

- Tell the app how much is already saved.
- Split savings into named parts, the way a category's amount is split (Emergency, Travel, …, plus "not split yet").
- Decide, near the end of each month, what happens to the money left over.

They said explicitly: **do not add leftovers to savings automatically.** "Automatically adding creates more problem than it solves."

## Goals

1. **A savings balance** with named parts. The first time, the owner enters a starting amount.
2. **Add money** and **Take out**, each with an amount, a part, a date and an optional note.
3. **Split** savings into parts in a dialog that works like the category split in the amount dialog. Whatever isn't in a part is "not split yet".
4. **The leftover card.** In the last 7 days of a month, a card at the top of Home shows the amount left so far and lets the owner lock one choice:
   - **Carry over.** Next month gets the leftover as money in, labelled "Carried over from {Month}".
   - **Put into savings**, into a part the owner picks ("not split yet" by default).
   - **Discard.** Nothing happens to the money.
5. If no choice is made by the time the month ends, the card stays for 7 more days. After that, the leftover is **discarded**. The owner can still add it by hand with "Add money" and a note.
6. **A take-out counts as money in** for its month, labelled "From savings". Spending what you took out therefore doesn't make the month look overspent. (Owner chose this over "take-out only lowers savings".)
7. **Add money never touches a month.** It is money from outside the monthly budget, such as a gift or extra money the owner decides to save. It is not counted as money out, and not as money in.
   - The only way income reaches savings is the leftover choice.
   - The starting amount, and adding back a discarded leftover by hand, are both plain Add money.
   - (Owner's decision.)
8. **Amounts follow reality.** A locked choice applies to whatever is actually left when the month ends, not the amount shown when it was locked. If the owner locks "carry over" with 50,000 left and then spends 10,000 more, 40,000 carries over. If they spend all of it, nothing carries. The owner confirmed this.

## Non-goals

- **Phone notifications.** The owner agreed to start with the card on Home. Notifications can come later if the card isn't enough.
- **Covering a month that goes below zero from savings.** Nothing is taken from savings on its own.
- **Carrying leftovers into category limits.** This was discussed and dropped. Carry over adds money in, not budget.
- **Changes to the monthly savings goal.** It still measures one month's in minus out.
- Sync, backups and multiple books. The app doesn't have these yet.

## Anti-goals (would make this a failure even if it works)

- Any money moving into or out of savings without the owner choosing it. The only automatic outcome allowed is discarding after 7 days, which moves nothing.
- Savings, next month and History disagreeing about the same amount.
- The month-end card nagging: it must not show when there's nothing to decide.

## Approaches considered

1. **A savings log** *(chosen by the owner)*. Every change is one row: the starting amount, Add money, Take out, moves between parts, and month leftovers. Balances are added up from the log, as the app already does for spending. Notes and history come for free, and mistakes can be undone.
2. **Only balances.** Each part's current amount is overwritten on every change. This is the least work, but there's no history and notes have nowhere to live.
3. **Savings as a spending category.** Putting money in would be an expense in a "Savings" category. This was ruled out: it puts savings into every month's Out and breaks the leftover and the goal.

## Design

### Words

- **Leftover** of a month: that month's money in minus money out, where money in includes "Carried over" and "From savings" (below). It counts only if it is above zero.
- **Settled month:** a month that has ended (the 1st of the next month has come).

### Data (schema v5)

- **`savings_parts`**: `id`, `name` (same rules as budget part names: 1 to 40 characters, trimmed), `position`, `archived`.
  - A removed part is archived, never deleted, so the history still shows its name.
  - Archiving a part with money moves its balance to "not split yet", which is written as a move row.
- **`savings_moves`**: `id`, `date` (`YYYY-MM-DD`), `kind` (`add`, `take`, `move`), `amount` (> 0), `from_part` (nullable), `to_part` (nullable; null means "not split yet"), `note` (nullable), `created_at`.
  - `add` puts money in, `take` takes it out, and `move` shifts money between parts.
  - The starting amount is an `add` row with the note "Starting amount".
- **`month_choices`**: `month` (`YYYY-MM`, primary key), `choice` (`carry`, `save`, `discard`), `part_id` (nullable, for `save`), `chosen_at`.
  - No row means no choice was made. If 7 days have passed since the month ended, no row means discarded. Nothing is written for the automatic discard.
- **Nothing derived is stored**, as elsewhere in the app (SPEC: totals are computed, never persisted):
  - Leftover amounts come from entries.
  - Savings balances are: the log, plus the leftovers of months whose choice is `save`.
  - A month's "Carried over" money in is the previous month's leftover when that month's choice is `carry`.
- **Decimal conversion.** `setDecimals` converts `savings_moves.amount` along with the other tables.

### How the numbers are worked out

- **A month's money in** is:
  - its income entries;
  - plus "Carried over from {previous month}", when the previous month is settled with choice `carry` and its leftover is above zero;
  - plus "From savings", the sum of `take` rows dated in that month.
- **Chains.** Because carry over feeds the next month's leftover, the calculation walks forward month by month from the earliest month with a choice. The data is small, so working it out on load is fine.
- **Net and the goal.**
  - Home's Net is that month's In minus Out, with carry over and From savings included. This makes Net match the leftover.
  - The goal's "saved" is Net minus "Carried over". Otherwise the same money carried month after month would count towards every month's goal.
  - A percentage goal is a share of **income entries** only.
  - *(Builder's call, recorded here.)*
- **Leftovers into a part that no longer exists.** If a `save` choice points at a part that has since been removed, the leftover counts towards "not split yet" when the balances are worked out. *(Builder's call.)*
- **Savings balance per part:**
  - the sum of `add` rows into it, minus `take` rows from it, plus or minus `move` rows;
  - plus, for "not split yet" or the chosen part, each settled `save` month's leftover.
- **The current month before it ends:**
  - The card and Plan ahead show "about {amount}": the leftover so far.
  - Nothing is added to savings or to next month until the month is settled.
- **Late edits.** Editing a settled month's entries changes its leftover, and so changes what was carried or saved. This is intended: the numbers follow reality.
  - Because of this, a part can end up below zero. For example, October's leftover was saved and split, and then a late October expense was logged.
  - The split view shows this the same way the category split shows "over by": as "Over-split by {amount}" in the `over` colour.
  - Take out still refuses more than a part holds.
  - These actions are **allowed** even if they push a part below zero:
    - deleting a log row;
    - changing a settled `save` choice.

    Their confirm dialog says which part goes below zero and by how much. *(Builder's call.)*

### Home

- **The leftover card** sits at the top of Home, under the month title.
  - **Last 7 days of the month, leftover so far above zero, no choice yet.** The card reads "{Month}: {amount} left, {n} days to go", with three choices: Carry over, Put into savings (then pick a part), Discard.
    - Picking one locks it. The card then shows the locked choice ("Carrying over about 50,000 to November"), with **Change**.
  - **Leftover so far at or below zero.** No card.
  - **First 7 days after a month ends with no choice.** The card shows the final leftover with the same three choices. After 7 days it's gone.
    - If that leftover is at or below zero, there's no card.
  - **After the month ends with a choice locked,** a compact card confirms it for the 7 days, with **Change**. For example: "October: 40,000 carried over to November". This is where a choice gets changed after the month ends. *(Builder's call.)*
  - **Changing a choice.** A choice can be changed until 7 days after its month ends. After that, it's fixed.
  - **Months skipped while away.** The owner may not open the app for two months. Only months within their 7-day window get a card. Older ones were already discarded.
- **A Savings section** sits under the Savings goal section:
  - the total;
  - a tree of parts, using the existing `TreeList`, with "not split yet" last;
  - tapping it opens the Savings screen.
  - With no savings yet, it shows one line, "How much have you saved so far?", and a **Set starting amount** button. That opens Add money with the note set to "Starting amount".
- **In** includes "Carried over" and "From savings". The "of X expected" caption counts the carry-over as expected too.

### Savings screen

- **The total,** at display size, masked when amounts are hidden.
- **Parts** with balances, and "not split yet".
- **Actions:**
  - **Add money:** amount, part, date (default today), note.
  - **Take out:** amount, part, date (default today), note. The amount can't be more than the part holds.
  - **Split:** rows of name and amount, with the remainder shown as "Not split yet {amount}", "Fully split" or "Over by {amount}", the same as the amount dialog.
    - Saving writes `move` rows for the differences.
    - Renaming a part only changes its name.
    - Removing a part returns its money to "not split yet".
    - The total can't go over what's in savings: Save is blocked with "Over by …" and a heavy haptic.
- **History:** every log row and every settled `save` month, newest first, showing the date, a description and a signed amount. Descriptions look like:
  - "Added · Starting amount"
  - "Took out from Travel · Trip"
  - "Moved to Emergency"
  - "October leftover"

  Tapping a log row offers **Delete**. Leftover rows aren't deletable: change the month's choice instead, while it can still be changed.

### Plan ahead

- In the next month's Income section, an extra line, "Carried over from {Month}". It isn't a category and can't be tapped.
  - It shows "about {amount}" before the month ends and the real amount after.
  - It counts in Expected in.
  - It only appears when the choice is `carry` and the amount is above zero.

### Entries, History

- **Entries** lists "Carried over from {Month}" on the 1st of the month, and each "From savings" on its date. Both use a distinct dot and are marked as coming from savings. Tapping one opens the Savings screen, not the entry form.
- **History** month totals and the month detail include them in the same way.

### Look and feel

- The design system in `docs/design-system/` applies:
  - keycaps and haptics as mapped: medium on a write, heavy on a blocked save, selection on choices;
  - `LucentDialog` for every dialog;
  - `MaskedText` and `MoneyText` for every amount;
  - pixel icons only.
- A new pixel icon for savings is the builder's call, kept in the existing 12×12 style.
- The leftover card uses the `surface` panel, notch and hard shadow, like other cards.

### Version and docs

- The version becomes `0.8.0+8`.
- Update the README.
- Update `docs/SPEC.md`, the Home and data sections, and D6.
- Update `docs/SUMMARY.md`: "rolling unused money into next month" is no longer listed under not in v1.

## Left to the builder

- Widget structure and file layout. The suggestion is a `savings.dart` screen and `lib/data/savings.dart` for the calculations.
- Exact wording, other than the strings quoted above.
- The savings icon.
- How the forward walk over months is cached.

## Done when

- Every goal above works in both themes, with tests for:
  - the leftover rules: locking, an amount that follows reality, overspending to zero, auto-discard after 7 days, changing a choice in the window, skipped months;
  - carry over appearing in the next month's In, Plan and Entries;
  - take-out as money in;
  - split, add, take out and delete;
  - hidden amounts;
  - the schema v4 → v5 upgrade keeping existing data;
  - decimal conversion.
- Tests that depend on the date use an injectable clock, not `DateTime.now()`.
- `flutter analyze` is clean, `flutter test` passes, and CI builds the APK.
