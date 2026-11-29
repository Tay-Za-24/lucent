# PixelIcon

Lucent's own icons: each is a 12×12 grid of on/off cells, drawn 2px per cell at 24px (16px for inline use, 1.33px cells snapped to whole device pixels). They take the text colour around them.

The set: home, entries, budgets, history, settings, eye, eye-off, plus, close, chevron-left, chevron-right. The grids are the source of truth (`window.Lucent.icons` in the bundle; the same strings live in the app's `pixel_icons.dart`).

- Icons back up words; they never replace a label, except in icon keycaps, which always carry a tooltip and a screen-reader label.
- Add a new icon by drawing a new 12×12 grid with 2-cell strokes, so it reads at 24px. No anti-aliasing, no curves.
