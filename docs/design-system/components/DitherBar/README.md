# DitherBar

The pixel progress bar for budgets and the savings goal: a solid fill, a 4px checkerboard edge where the fill ends, and an empty track of sparse `ink-3` dots (one 2×2 cell lit in every 4×4).

- Provide a value in percent (it may pass 100). The fill takes `accent`; at 80–100% `caution`; past 100% `over`, full width.
- Always pair it with words or the percent in `label` (Departure Mono 11px) on the right, coloured like the fill. Colour alone never carries the state.
- Height 8px in rows, 12px (`--thick`) for the savings goal. Hard corners (`notch-0`).
- Motion: the fill grows in 12 pixel steps over 480ms when it first appears or the value changes. With reduced motion it appears at its value.

**In the app**: `DitherBar` is a `CustomPainter` on whole device pixels (cell = 2 logical px), animated with a stepped curve (`Curves.linear` sampled through `(t * 12).floor() / 12`). It replaces `BudgetBar` and the goal bar.
