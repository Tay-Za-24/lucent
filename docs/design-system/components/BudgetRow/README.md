# BudgetRow

One expense category for the month, used on Home and Budgets.

- Left: an 8×8 pixel square in the category's `cat-*` colour (replaces the round dot everywhere).
- Middle: name in `item` (Geist Mono 500), then `caption` in `ink-2`: "K 32,400 of K 50,000 spent", or "K 4,000 spent" with no limit.
- Right: what's left in `body-amount`, or "Over by K 10,000" in `over`, or "No limit" in `label`.
- Below, spanning name to edge: the `DitherBar` with its percent. Hidden when the ring view is on, or when there's no limit.
- Rows sit on `bg` with 16px padding and a `line` hairline between them, inset 16. Tapping opens the amount dialog.
