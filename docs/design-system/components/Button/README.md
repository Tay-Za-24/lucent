# Button

Buttons are keycaps: a face with a square pixel notch sitting on a hard shadow block (`shadow-key`, `shadow-key-accent`). Pressing moves the face down into its shadow and fires a light haptic tick.

- **Primary** (`accent` face, `on-accent` text, `shadow-key-accent`): the one action a screen or dialog is for, such as Save. At most one per view.
- **Neutral** (`raised` face, `line-strong` edge, `shadow-key`): other actions (Set goal, month arrows).
- **Ghost** (no face, `accent` text): Cancel, Use usual, Add a part. Pressing tints it `accent-soft`; it doesn't drop.
- **Icon keycap**: 44×44, a 12×12 pixel icon at 24px. Always has a tooltip and screen-reader label.
- **Add button** (FAB): 56×56 primary keycap, `notch-2`, `shadow-float` offset (6px).
- **Disabled**: flat `surface` face, `ink-3` text, no shadow, no haptic.

Labels are verbs in sentence case, set in `button` (Geist Mono 600, 14/20). Touch target at least 44×44.

**In the app**: a `Keycap` widget wraps `GestureDetector`; on tap-down it translates the face by the shadow offset and calls `HapticFeedback.lightImpact()` (primary Save: `mediumImpact()`). The notch is a custom `ShapeBorder` (`PixelNotchBorder`, 2px or 4px). Focus shows a 2px `focus` ring 2px outside.
