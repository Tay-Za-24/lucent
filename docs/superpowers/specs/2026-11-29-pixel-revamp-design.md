# Lucent 0.7.0: pixel revamp

The owner approved the design system on 2026-11-29: "this is exactly how i wanted it. for the theme, go with fluorite." This revamp applies it to the whole app, in both themes.

The source of truth is `docs/design-system/`:
- `README.md` is the brand book: principles, voice, colour, type, space, motion, haptics, icons, and hidden amounts.
- `tokens.json` holds every value.
- `components/<Name>/README.md` and `preview.html` describe each part. Open a preview in a browser to see it; `components/bundle.css` has the exact CSS.

This spec records only the decisions the app needs on top of that.

## Goals

- The app looks and feels like the previews: Obsidian (dark) and Quartz (light) grounds with the Fluorite accent. Money and interface text use Geist Mono, sentences use Geist, and pixel labels use Departure Mono.
- Buttons you can press are keycaps that sit on hard shadows, drop into them when pressed, and give a haptic tick.
- The pixel details:
  - square notched corners;
  - dithered progress bars that fill in steps;
  - 12×12 pixel icons instead of Material icons;
  - a pixel crystal with a one-time glint when the month's savings goal is first reached;
  - tree lines for split parts;
  - a pixel mask for hidden amounts.
- The amount dialog is re-spaced as in `components/AmountDialog`. This was the owner's first complaint: rows touched and floating labels collided.
- Both themes get equal care. Dark is the default look, but the owner uses light often enough to notice problems.

## Non-goals

- No change to data, the store, the database, or what any screen does. Every flow, key (`Key('...')`), tooltip and screen-reader label stays the same.
- No new screens or features.

## Decisions

1. **Fonts.**
   - Bundle TTF/OTF files (Flutter can't use woff2):
     - Geist 400/500/600 and Geist Mono 400/500/600 from the `geist` npm package (`dist/fonts/geist-sans`, `dist/fonts/geist-mono`);
     - Departure Mono Regular `.otf`.
   - Put the licences at `assets/fonts/geist/LICENSE.txt` and `assets/fonts/departure-mono/LICENSE.txt`. Register both with `LicenseRegistry`.
   - Remove Inter, its licence asset and its registration.
2. **Tokens.**
   - `LucentColors` takes the token names from `tokens.json` (camelCase): `bg, surface, raised, line, lineStrong, keycap, ink, ink2, ink3, accent, accentKeycap, onAccent, accentSoft, caution, over, categories`. Fluorite values only.
   - `LucentText` takes the type roles: `displayAmount, headlineAmount, bodyAmount, title, item, button, body, caption, label, pixelDisplay`.
   - Spacing constants go in a `Space` class (4, 8, 12, 16, 24, 32, 48).
3. **Uppercase.** The `label` role is uppercase. Flutter has no text-transform, so the widgets that use `label` uppercase their own string; callers pass normal case. Tests that look for tab or section names update to the uppercase text.
4. **Hidden amounts.**
   - `shownMoney`, `shownPercent` and the `hiddenAmount` sentinel keep their string API. Caption strings are still built the same way.
   - A `MaskedText` widget renders any such string and swaps each sentinel run for a `PixelMask` `WidgetSpan`:
     - a dithered `ink-2` checkerboard about 5 characters wide for money;
     - about 2 characters wide for a percentage.
   - `MoneyText` uses `PixelMask` directly. Screen readers still hear "Amount hidden". Fields being typed in are never masked.
5. **Material stays underneath.** `MaterialApp`, `Scaffold`, `TextField`, `showDialog`, `showDatePicker` and `SnackBar` are kept, with themes set to the tokens: notched shapes, hard shadows, no ripples on keycaps, no blur elevation anywhere.
   - Buttons, segmented controls, chips, radios, switches, the nav bar and the FAB are replaced with Lucent widgets.
   - Switches become a two-segment Choice or a keycap toggle. Implementers pick whichever reads clearest and note it.
6. **Dialogs.** A `LucentDialog` shell has:
   - a `surface` panel, a `line` edge, `notch-2`, a 6px `keycap` hard shadow, and 24px padding;
   - a title in `title`;
   - actions right-aligned: ghost buttons then one primary.

   Every `AlertDialog` moves to it.
7. **Haptics.** Use `HapticFeedback`, as mapped in the README:
   - `lightImpact`: keycaps, the add button, the eye toggle.
   - `selectionClick`: tabs, Choice, month arrows.
   - `mediumImpact`: a Save that writes, and Goal reached.
   - `heavyImpact`: a Save blocked by an error.

   Plain row taps and scrolling give no haptic.
8. **Motion.**
   - Stepped curves only:
     - bars fill in 12 steps over 480ms;
     - the mask dissolves in 4 steps over 160ms;
     - keycaps drop in one 60ms frame;
     - the glint plays in 4 frames over 900ms.
   - `MediaQuery.disableAnimations` shows the final state at once.
   - The goal glint plays once per month: remember the month in memory for the session. No database change.
9. **Budget ring.** The ring view stays as an option. It keeps the category slices but gets butt caps and square gaps. Its centre text uses the new type.
10. **Screenshots.** A screenshot test loads the real fonts and writes PNGs of the main screens in both themes to `build/screenshots/`, for review. It is tagged and skipped by the normal `flutter test` run.

## Done when

- Every screen and dialog uses the new tokens, type and widgets, with no Material icons left in `lib/`.
- `flutter analyze` is clean and `flutter test` passes. Existing behaviour tests keep their meaning; only finders that named old widget types or mixed-case labels change.
- The screenshots look like the previews in both themes.
- `docs/SPEC.md` §5 points to the design system. The README is updated, the version is `0.7.0+7`, and CI builds the APK.
