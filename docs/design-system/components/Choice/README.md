# Choice

A segmented choice between two or three options, used for "Only December 2026" versus "Usual from December 2026 on", Expense versus Income, and the theme setting.

- Each segment is a `notch-1` box on `raised` with a `line-strong` edge; a small `label` line on top names the option, the second line gives the detail.
- Selected: `accent-soft` ground, 2px `accent` edge, `accent` text. Selection fires `HapticFeedback.selectionClick()`.
- Segments share the width equally, 8px apart, at least 44px tall.
