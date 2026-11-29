# NavBar

**Top bar**: the month in `title` (Geist Mono 600) on the left; on Home, the eye keycap on the right (ghost icon button, "Hide amounts" / "Show amounts"). No app bar fill: it sits on `bg`.

**Tab bar**: five tabs on `surface` with a `line` hairline on top. Each tab is a 12×12 pixel icon over a `label` (Departure Mono 11, uppercase). The current tab is `accent` with a 2px `accent` bar along the top edge; the others `ink-2`. Switching tabs fires `HapticFeedback.selectionClick()`.
