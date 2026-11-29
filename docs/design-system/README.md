Lucent is a private, offline budget tracker. This system gives it a calm, crafted look: obsidian and quartz grounds, one mineral accent, money set in mono, and small pixel details (dithered bars, pixel icons, a pixel crystal) that give it personality without noise.

## Principles

1. **Calm first.** Low-glare grounds, warm off-white text in dark, no gradients, no glow. Motion is short, stepped and rare. Nothing blinks on its own.
2. **Numbers are the hero.** The one key figure per screen is `display-amount`; everything around it is quieter (`label`, `caption`, `ink-2`).
3. **Pixels as accent, not costume.** Pixel type (`label`) is for short uppercase labels and percentages only; sentences stay in Geist. Pixel shapes show up in bars, icons, tree lines and notches, always on whole-pixel grids.
4. **Things you can press look pressable.** Keycaps sit on hard shadows and drop into them with a haptic tick. Things you can't press have no shadow.
5. **State is never colour alone.** Caution and over always come with words or a percent.

## Voice

Plain, short, friendly. Sentence case for buttons and titles ("Add a part", "Plan ahead"); uppercase only inside `label`. Address the person as "you". No exclamation marks, no emoji. Real examples: "Leave empty for none.", "Not split yet K 70,000", "Over by K 10,000", "Enter an amount greater than zero."

Money: symbol, a space, then the number ("K 1,200,000"); a true minus sign before the symbol ("−K 36,200"); "+" and `accent` for income. Months in full: "December 2026". Dates: "Tue, 29 Sep".

## Colour

Two themes from one set of tokens: **Obsidian** (dark, the home theme) and **Quartz** (light). Both get equal care.

- Grounds step up: `bg` → `surface` (dialogs, fields, tab bar) → `raised` (neutral keycaps).
- Text: `ink` for primary text and amounts, `ink-2` for captions, labels and currency symbols, `ink-3` for disabled text and empty dither cells only.
- `accent` (Fluorite) marks the one thing that matters: primary keycaps, focus, selection, progress fill, income. Text on an accent fill is `on-accent`, never literal white. Tinted selection uses `accent-soft`.
- `caution` (amber) at 80% of a budget; `over` (coral) past it. Never alarm red.
- `line` draws hairlines and nothing that must be seen; control edges use `line-strong` (3:1 or more).
- `cat-1`…`cat-8` are category swatches for 8×8 pixel squares and ring slices only. Store the index, not the colour.
- Every text token's note lists the grounds it passes 4.5:1 on, in both themes.

The signature colour is still a choice: see **Palette options** under Direction. Fluorite is in use.

## Type

Three families, each with one job:
- **Geist Mono** for money and interface: `display-amount`, `headline-amount`, `body-amount`, `title`, `item`, `button`. Figures are tabular.
- **Geist** for sentences: `body` and `caption`.
- **Departure Mono** (pixel) for `label` (11px, uppercase, +0.6px tracking) and `pixel-display` (22px). Only at 11px or 22px so its pixels land on whole pixels.

All three are bundled in the app (SIL Open Font License); nothing is downloaded. Register each LICENSE with Flutter's `LicenseRegistry`. Nothing smaller than 11px.

## Space and shape

- Spacing on a 4px base: `space-1` 4 … `space-7` 48. Screen side margin `space-4`; between sections `space-5`/`space-6`; stacked fields and part rows `space-3`.
- Corners are square pixel notches, not curves: `notch-1` (2px) for keycaps, fields and tags; `notch-2` (4px) for dialogs and the add button; bars and pixel squares are hard (`notch-0`).
- Shadows are hard blocks offset straight down, no blur: `shadow-key` (3px) for neutral keycaps, `shadow-key-accent` for primary, `shadow-float` (6px) for dialogs and the add button. Lists and in-page rows have no shadow; they sit on `bg` divided by `line` hairlines.

## Motion

Motion moves in steps, like pixels, and stays under half a second.
- Bars fill in 12 steps over 480ms when they appear or change.
- Hiding amounts dissolves digits into the pixel mask in 4 steps over 160ms.
- Keycaps drop into their shadow in one 60ms frame.
- The pixel crystal glints once (900ms) when the month's savings goal is first reached.
- Nothing loops; no page-load sequences. When the system asks for reduced motion, everything appears in its final state.

## Haptics

Every press you can feel matches what it does (Flutter `HapticFeedback`, no extra permission):
- `lightImpact`: any keycap press, the add button, the eye toggle.
- `selectionClick`: tabs, segmented choices, the month arrows, theme setting.
- `mediumImpact`: Save that writes something, and Goal reached.
- `heavyImpact`: a Save blocked by an error, alongside the error text.
No haptic on scrolling or plain row taps.

## Iconography

Lucent draws its own 12×12 pixel icons (see PixelIcon), rendered at 24px (2px cells) in the surrounding text colour. No Material icons, no emoji. The logo crystal appears in-app as a pixel sprite (PixelCrystal); the smooth logo stays the app icon.

## Hidden amounts

The eye on Home hides every amount and money percentage. Digits become a dithered pixel block in `ink-2`, the currency symbol stays, signs disappear, and screen readers hear "Amount hidden". Bars, rings and tree lines stay. Text fields being typed in are never masked.
