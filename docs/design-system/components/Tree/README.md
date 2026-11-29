# Tree

Sub-items hang under their parent on 2px pixel tree lines (`line-strong`): a vertical stem and a short branch into each item, the last branch closing the stem like `└`.

- Used for a category's split parts on the Plan screen, and anywhere a list has one level of children.
- Item text is `item` at 14px in `ink-2`, amounts right-aligned in `ink-2` with tabular figures. The parent stays `ink`.
- The last line can be the remainder: "not split yet K 50,000" in `ink-3`, or "over by K 10,000" in `over`. "Fully split" shows no remainder line.
- On Plan, show every part (no "+2 more"): the tree is the point. Long names wrap; amounts never truncate.

**In the app**: a `TreeList` widget; the connector is a `CustomPainter` drawing two 2px rectangles per row, so it stays crisp at any text size.
