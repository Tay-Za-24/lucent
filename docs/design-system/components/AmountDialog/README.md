# AmountDialog

The one box for a category's amount in a month (Plan screen and Budgets tab), re-spaced so nothing touches.

Order, top to bottom, 24px (`space-5`) between blocks:
1. Title in `title`: "Personal use · December 2026".
2. The amount `TextField` (label "Limit", or "Expected income" for income) with its helper.
3. The `Choice`: "Only December 2026" / "Usual from December 2026 on". It sits right under the amount because it applies to the amount and the parts alike, and stays visible however many parts there are.
4. **Split** (hidden while the amount is empty): a hairline, then a header with `label` "Split" on the left and the remainder on the right ("Not split yet K 70,000" in `ink-2`, "Fully split" in `accent`, "Over by K 10,000" in `over`). Then one row per part, 12px (`space-3`) apart: a "Name" field, an "Amount" field (128px), a remove icon. Then a ghost "Add a part".
5. Actions, right-aligned: ghost "Cancel", primary "Save". "Use usual (K 6,000)" is a ghost button on the left when the month has its own amount.

Every field keeps its own label above it, so empty rows still say what goes where. The later-change warning shows as `caption` under the Choice when "Usual from" is selected. A bad part row shows its error under the field that's wrong, and Save fires a heavy haptic instead of closing.

The dialog is a `surface` panel with a `line` edge, a `notch-2` notch and `shadow-float` (6px hard shadow). The amount field has focus when it opens.
