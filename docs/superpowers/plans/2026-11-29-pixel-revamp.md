# Pixel Revamp Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restyle every screen of Lucent to the approved design system: Fluorite accent, Obsidian and Quartz themes, mono and pixel type, keycaps with haptics, dither bars, pixel icons, a crystal glint, tree parts, and a pixel mask. Behaviour does not change.

**Architecture:**
- New tokens live in `lib/theme.dart`.
- Two new widget files hold the kit:
  - `lib/widgets/pixel.dart` holds the painted pixel parts;
  - `lib/widgets/controls.dart` holds the keycaps, fields, choices, dialog, tags, tree and tab bar.
- Screens then swap Material controls for the kit one group at a time.
- Material stays underneath (`MaterialApp`, `Scaffold`, `TextField`, `showDialog`, `showDatePicker`, `SnackBar`).

**Tech Stack:** Flutter 3.47.5 / Dart 3.13, sqflite (tests use sqflite_common_ffi), `HapticFeedback` from `flutter/services.dart`. No new packages.

**Spec:** `docs/superpowers/specs/2026-11-29-pixel-revamp-design.md`. The source of truth for looks is `docs/design-system/`:
- `README.md`;
- `tokens.json`;
- `components/*/README.md`;
- `components/*/preview.html`, with the exact CSS in `components/bundle.css` and the icon and crystal grids in `components/bundle.js`.

Read the README of every component your task touches before writing it.

## Global Constraints

- Fluorite colour values only. The values are copied from `docs/design-system/tokens.json`; never invent a colour.
- Fonts: `Geist Mono` for amounts, title, item and button. `Geist` for body and caption. `Departure Mono` for label (11px, uppercase, letterSpacing 0.6) and pixelDisplay (22px). Nothing below 11px. Amount styles use `FontFeature.tabularFigures()`.
- No Material icons anywhere in `lib/` once Task 7 is done (`grep -rn "Icons\." lib` is empty). No ripples on keycaps, no blurred elevation (`elevation: 0` everywhere).
- Keep every existing `Key('…')`, tooltip and screen-reader label, on the same kind of thing. A key that sat on a `TextField` stays on the `TextField`.
- Copy: sentence case, no exclamation marks, no emoji. The `label` role shows uppercase: the widget that renders it uppercases the string, and callers pass sentence case.
- Haptics (`HapticFeedback`):
  - `lightImpact`: keycap press, the add button, the eye toggle.
  - `selectionClick`: tab change, Choice change, month arrows.
  - `mediumImpact`: a Save that writes, and Goal reached.
  - `heavyImpact`: a Save blocked by an error.
  - None on plain row taps.
- Motion: stepped only, and `MediaQuery.disableAnimations` shows the final state at once.
  - Bars: 12 steps over 480ms.
  - Mask: 4 steps over 160ms.
  - Keycap drop: 60ms.
  - Glint: 4 frames over 900ms.
- Spacing comes only from `Space`: 4, 8, 12, 16, 24, 32, 48. The screen side margin is 16.
- After every task, `flutter analyze` is clean and `flutter test` passes. Only change a test's finders, never what it checks.
- Flutter is at `/home/user/sdk/flutter/bin/flutter`. Run commands from `/home/user/lucent`.

## Review Focus

1. **Hidden amounts on every new surface.** Dither bar percents, tree part amounts, the Plan totals and the dialog's "Use usual (…)" must all mask, and none may leak a digit. Task 3 tests `MaskedText`. Tasks 4 and 5 add a leak check per screen.
2. **Large text scale (1.6×) and narrow phones (320dp).**
   - Keycap labels, part rows and the tab bar labels must not overflow.
   - Amounts never truncate; they scale down instead.
   - Task 3 adds an overflow test for `LucentButton` and `ChoiceSegments` at 320dp and 1.6×. Task 4 adds one for Home and Task 5 one for the amount dialog.
3. **Disabled controls.** A null `onPressed` must not fire a haptic or drop the face, and it must say disabled to screen readers. Example: the month arrows at the ends of the range. Tested in Task 3 and Task 5.
4. **Keyboard and focus.** Keycaps activate on Enter and Space and show the 2px focus ring. The amount field still autofocuses when the dialog opens. Tested in Task 3 and Task 5.
5. **The light theme.** Every surface reads in Quartz: keycap shadows show, `line-strong` edges are visible, `on-accent` is white. Task 2 has a token test, and Task 8's screenshots cover both themes.

---

### Task 1: Fonts, tokens, theme

**Files:**
- Add fonts:
  - `assets/fonts/geist/{Geist-Regular,Geist-Medium,Geist-SemiBold,GeistMono-Regular,GeistMono-Medium,GeistMono-SemiBold}.ttf` and `assets/fonts/geist/LICENSE.txt`, from `/home/user/sdk/fonts-src/geist/package/dist/fonts/geist-sans/`, `.../geist-mono/` and `/home/user/sdk/fonts-src/geist/package/LICENSE.txt`.
  - `assets/fonts/departure-mono/DepartureMono-Regular.otf` and `assets/fonts/departure-mono/LICENSE.txt`, from `/home/user/sdk/fonts-src/departure-mono/public/assets/DepartureMono-Regular.otf` and `/home/user/sdk/fonts-src/departure-mono/LICENSE`.
- Delete: `assets/fonts/Inter*.ttf`, `assets/fonts/LICENSE.txt`
- Modify:
  - `pubspec.yaml` (fonts and assets);
  - `lib/main.dart` (register both licences);
  - `lib/theme.dart` (rewrite);
  - every `lib/` file that reads an old colour or text name (rename only).
- Test: `test/theme_test.dart`

**Interfaces:**
- Produces:
  - `LucentColors` fields `bg, surface, raised, line, lineStrong, keycap, ink, ink2, ink3, accent, accentKeycap, onAccent, accentSoft, caution, over` (all `Color`), plus `List<Color> categories` and `Color category(int i)`.
  - `static const LucentColors dark` and `static const LucentColors light`.
  - `LucentText` fields `displayAmount, headlineAmount, bodyAmount, title, item, button, body, caption, label, pixelDisplay` (all `TextStyle`), with `factory LucentText.of(LucentColors c)`.
  - `class Space { static const double s1 = 4, s2 = 8, s3 = 12, s4 = 16, s5 = 24, s6 = 32, s7 = 48; }`.
  - `context.colors` and `context.text` are unchanged.
  - `buildTheme(Brightness)`.
  - Font family names `'Geist'`, `'Geist Mono'`, `'Departure Mono'`.

- [ ] **Step 1: Write the failing tests** in `test/theme_test.dart`:
  - `dark tokens are Fluorite on Obsidian`: `LucentColors.dark` has `bg == Color(0xFF0D0E12)`, `accent == Color(0xFF7DDBC4)`, `accentKeycap == Color(0xFF2F8F7A)`, `onAccent == Color(0xFF0D0E12)`, `keycap == Color(0xFF050608)` and `lineStrong == Color(0xFF6A7080)`.
  - `light tokens are Fluorite on Quartz`: `LucentColors.light` has `bg == Color(0xFFF2F3F5)`, `accent == Color(0xFF0F7260)`, `onAccent == Color(0xFFFFFFFF)`, `keycap == Color(0xFFC3C8D2)`, `ink == Color(0xFF16181E)` and `ink3 == Color(0xFF7D838F)`.
  - `type roles use the three families`: `LucentText.of(LucentColors.dark)` gives
    - `displayAmount`: family `'Geist Mono'`, size 40, w600, tabular figures, `height == 44/40`;
    - `label`: family `'Departure Mono'`, size 11, letterSpacing 0.6, color `ink2`;
    - `body`: family `'Geist'`, size 15;
    - `caption`: size 13, color `ink2`;
    - `pixelDisplay`: size 22.
  - `font licences are registered`: after `registerFontLicences()` (see Step 3), `LicenseRegistry.licenses` contains entries whose packages include `'Geist font'` and `'Departure Mono font'`.

- [ ] **Step 2: Run to verify failure.** Run `flutter test test/theme_test.dart`. Expected: compile errors (no `bg`, `registerFontLicences`).

- [ ] **Step 3: Implement.**
  - Copy the font files.
  - In pubspec, add families `Geist` (400/500/600), `Geist Mono` (400/500/600) and `Departure Mono` (400). Add both licence assets and drop Inter.
  - In `lib/main.dart`, add a top-level `void registerFontLicences()` that registers each licence with `LicenseEntryWithLineBreaks(['Geist font'], …)` and `(['Departure Mono font'], …)`, and call it from `main`.
  - Rewrite `lib/theme.dart`:
    - Take every value from `tokens.json`. Line heights are the heights in `tokens.json` divided by size.
    - Type roles: `item` is Geist Mono 15/20 w500; `button` is Geist Mono 14/20 w600 +0.2; `title` is Geist Mono 18/24 w600 −0.2; `label` is Departure Mono 11/16, colour `ink2`.
  - `buildTheme`:
    - `fontFamily: 'Geist'`, scaffold `bg`, `splashFactory: NoSplash.splashFactory`, `elevation: 0` everywhere.
    - Dialog, date picker, snack bar and bottom sheet: `surface` with a 1px `line` side, using `RoundedRectangleBorder` radius 4 until Task 2 brings the notch border.
    - Input decoration theme: filled `surface`, `OutlineInputBorder` radius 2 with a `lineStrong` side, focused 2px `accent`, error 2px `over`.
    - Text selection uses `accent`.
    - Keep the old Material button themes recoloured so screens still look sane until they are revamped.
  - Rename across `lib/`:
    - `background→bg`, `textPrimary→ink`, `textSecondary→ink2`, `textTertiary→ink3`, `hairline→line`;
    - `track` becomes `line` (the old bars are replaced in Task 2);
    - every old `text.label` use becomes `text.item`, because `label` now means the pixel eyebrow.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: no issues, and all tests pass, including the 4 new ones.
- [ ] **Step 5: Commit** with the message `Geist, Geist Mono and Departure Mono; Fluorite tokens`.

---

### Task 2: Pixel parts

**Files:**
- Create: `lib/widgets/pixel.dart`
- Test: `test/pixel_test.dart`

**Interfaces:**
- Consumes: `LucentColors` and `LucentText` (Task 1).
- Produces:
  - `class PixelNotchBorder extends OutlinedBorder { const PixelNotchBorder({this.notch = 2, super.side}); final double notch; }`.
    - The outline is the rectangle with a `notch × notch` square cut from each corner: a stepped corner, not a diagonal.
    - Implements `getOuterPath`, `getInnerPath`, `paint` (it strokes `side` along the stepped path), `copyWith`, `scale` and `lerp`.
  - `class HardShadow extends StatelessWidget { const HardShadow({required this.child, required this.color, this.offset = 3, this.notch = 2}); }`. It paints the notched shape filled with `color`, shifted down by `offset`, behind `child`. The layout size is the child's size plus `offset` at the bottom. Nothing is drawn when `offset == 0`.
  - `class PixelGlyph { const PixelGlyph(this.rows); final List<String> rows; }`. In the rows, `'#'` is on and anything else is off.
  - `abstract final class PixelIcons` holds `static const PixelGlyph home, entries, budgets, history, settings, eye, eyeOff, plus, close, chevronLeft, chevronRight`. Copy the grids exactly from `docs/design-system/components/bundle.js`.
  - Three more 12×12 glyphs for icons the app needs that the bundle lacks: `trash` (Delete entry), `calendar` (date field) and `edit` (Edit category). Draw them with 2-cell strokes in the same style.
  - `class PixelIcon extends StatelessWidget { const PixelIcon(this.glyph, {super.key, this.size = 24, this.color, this.semanticLabel}); }`.
    - It paints cells of `size / 12`, snapped to whole device pixels (`(cell * dpr).floorToDouble() / dpr`, at least 1 device pixel). The glyph is centred in `size`.
    - The colour defaults to `IconTheme.of(context).color`, then `ink`.
    - It is excluded from semantics unless `semanticLabel` is set.
  - `class PixelCrystal extends StatefulWidget { const PixelCrystal({super.key, this.cell = 2, this.glint = false}); }`.
    - It draws the 15×17 sprite from `bundle.js`: `'o'` is `lineStrong`, `'#'` is `ink2`. The size is `15*cell × 17*cell`.
    - When `glint` becomes true (or starts true), it plays the 4-frame accent sparkle once over 900ms at the shoulder (cells around column 10, row 4), drawn as a 4-point plus of `accent` cells. After that it stays still.
    - With reduced motion, the sparkle shows still and fades out over 900ms without moving.
    - Use `Key('crystal-glint')` on the sparkle layer while it is visible.
  - `double ditherStep(double t)` returns `(t * 12).floor() / 12` (public so tests can check it).
  - `Color meterColor(LucentColors c, double percent)`: `over` when > 100, `caution` when ≥ 80, otherwise `accent`.
  - `class DitherBar extends StatefulWidget { const DitherBar({super.key, required this.percent, this.height = 8}); final double percent; }`.
    - It is a `CustomPainter` on 2-logical-px cells:
      - a solid fill up to `min(percent, 100)%`, in `meterColor`;
      - a 4px (2-cell) checkerboard edge where the fill ends;
      - an empty track of `ink3` 2×2 dots, one lit in every 4×4.
    - `percent == 0` draws only the track.
    - It animates from the old value to the new one with `ditherStep` over 480ms, and is instant with reduced motion.
    - Semantics: none, because the label beside it speaks.
  - `class PixelMask extends StatefulWidget { const PixelMask({super.key, this.chars = 5, required this.style}); }`.
    - It is an `ink2` 2px checkerboard block. Its width is `chars` × the advance of `'0'` in `style`, and its height is the cap height (`fontSize * 0.72`).
    - On first build it dissolves in over 4 steps across 160ms; with reduced motion it appears at once.

- [ ] **Step 1: Write failing tests** in `test/pixel_test.dart`, each pumping inside `MaterialApp(theme: buildTheme(Brightness.dark))`:
  - `notch border cuts square corners`: for `PixelNotchBorder(notch: 4)` on `Rect.fromLTWH(0, 0, 40, 20)`, `getOuterPath(...).contains(Offset(1, 1))` is false. `contains(Offset(5, 1))`, `contains(Offset(1, 5))` and `contains(Offset(20, 10))` are true.
  - `icon grids are 12 by 12`: every `PixelIcons` glyph has 12 rows of 12 characters, checked through a list that names all 14 glyphs.
  - `pixel icon snaps cells to device pixels`: at `tester.view.devicePixelRatio = 2.75` with `PixelIcon(PixelIcons.home, size: 16)`, the painter's cell size times 2.75 is a whole number. Expose `static double snappedCell(double size, double dpr)` on `PixelIcon` and test that.
  - `dither steps`: `ditherStep(0.5)` is `0.5`, `ditherStep(0.51)` is `0.5`, `ditherStep(0.99)` is `11/12` and `ditherStep(1)` is `1`.
  - `meter colours`: `meterColor` gives `accent` at 79, `caution` at 80 and at 100, and `over` at 100.5.
  - `dither bar reaches its value in 480ms`: pump `DitherBar(percent: 60)`, then `pump(240ms)`. The painter progress is between 0 and 0.6 and is a multiple of 0.05 (600/12). After `pump(300ms)` it is exactly 0.6. Expose the current fraction as `DitherBarState.shown` and annotate it `@visibleForTesting`.
  - `dither bar is still under reduced motion`: inside `MediaQuery(data: MediaQueryData(disableAnimations: true))`, the first frame already has `shown == 0.6`.
  - `crystal glint plays once`: pump `PixelCrystal(glint: false)`, then rebuild with `glint: true`. `find.byKey(Key('crystal-glint'))` finds one widget. After `pump(1s)` it finds nothing. A rebuild with `glint: true` again still finds nothing.
  - `mask has no digits and is sized`: the width of `PixelMask(chars: 5, style: …bodyAmount)` is 5 × the advance of `'0'`, within 0.5.
- [ ] **Step 2: Run to verify failure.** Run `flutter test test/pixel_test.dart`. Expected: compile errors.
- [ ] **Step 3: Implement** `lib/widgets/pixel.dart` to the interfaces above, porting the shapes from `bundle.css` (`.lc-dither`, `.lc-mask`) and `bundle.js` (grids).
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Pixel parts: notch border, hard shadow, icons, crystal, dither bar, mask`.

---

### Task 3: Controls kit

**Files:**
- Create: `lib/widgets/controls.dart`
- Modify: `lib/widgets/common.dart` (add `MaskedText`)
- Test: `test/controls_test.dart`

**Interfaces:**
- Consumes:
  - from Task 2: `PixelNotchBorder`, `HardShadow`, `PixelIcon`, `PixelGlyph`, `PixelIcons`, `PixelMask`;
  - from Task 1: `Space`;
  - from `common.dart`: `hiddenAmount`.
- Produces:
  - Haptics:
    - `enum Haptic { none, light, selection, medium, heavy }`;
    - `Future<void> fireHaptic(Haptic h)`, which maps to `HapticFeedback.lightImpact` / `selectionClick` / `mediumImpact` / `heavyImpact`.
  - Keycap:
    - `enum KeycapKind { primary, neutral, ghost }`;
    - `class Keycap extends StatefulWidget { const Keycap({super.key, required this.onPressed, required this.child, this.kind = KeycapKind.neutral, this.haptic = Haptic.light, this.tooltip, this.semanticLabel, this.notch = 2, this.depth = 3, this.minSize = const Size(44, 44), this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12)}); final VoidCallback? onPressed; }`.
    - Faces:
      - primary is `accent` with `on-accent` content and an `accentKeycap` shadow;
      - neutral is `raised` with a 1px `lineStrong` side and a `keycap` shadow;
      - ghost has no face and no shadow, `accent` content, and an `accentSoft` tint while pressed.
    - Pressing:
      - on pointer down the face moves down by `depth`, the shadow hides, and the haptic fires at once;
      - on up or cancel it returns;
      - `onPressed` fires on tap up inside.
    - Disabled (`onPressed == null`): a flat `surface` face, `ink3` content, no shadow, no haptic, `Semantics(enabled: false)`.
    - Built on `FocusableActionDetector` so Enter and Space activate it; focus shows a 2px `accent` ring 2px outside the notch.
    - It sets `DefaultTextStyle` to `text.button` and `IconTheme` to the content colour for its child.
  - `class LucentButton extends StatelessWidget { const LucentButton(this.label, {super.key, required this.onPressed, this.kind = KeycapKind.neutral, this.haptic = Haptic.light, this.icon, this.expand = false}); final String label; final PixelGlyph? icon; }`. It is a `Keycap` with an optional 16px icon, 8px gap, then the label. The label wraps at most 2 lines and is centred.
  - `class IconKeycap extends StatelessWidget { const IconKeycap(this.glyph, {super.key, required this.tooltip, required this.onPressed, this.kind = KeycapKind.ghost, this.haptic = Haptic.light}); final String tooltip; }`. It is 44×44 with a 24px `PixelIcon`, `Tooltip(message: tooltip)`, and the semantics label = tooltip.
  - `class AddKeycap extends StatelessWidget { const AddKeycap({super.key, required this.tooltip, required this.onPressed}); }`: a 56×56 primary keycap, `notch: 4`, `depth: 6`, a plus icon, light haptic.
  - Tags:
    - `enum TagKind { usual, month, archived }`;
    - `class Tag extends StatelessWidget { const Tag(this.text, {super.key, this.kind = TagKind.usual}); }`. It shows `text.label` uppercased in a `notch-1` outline. Colours follow `components/Tag/README.md`.
  - `class LucentField extends StatefulWidget { const LucentField({super.key, this.fieldKey, this.label, this.controller, this.helper, this.error, this.prefix, this.hint, this.autofocus = false, this.keyboardType, this.inputFormatters, this.textCapitalization = TextCapitalization.none, this.onChanged, this.onSubmitted, this.money = false, this.maxLines = 1, this.focusNode}); final Key? fieldKey; final String? label; }`.
    - The label shows above the box in `text.label`, uppercased, with an 8px gap.
    - The box is a `surface` `ShapeDecoration(PixelNotchBorder(notch: 2, side: …))`:
      - 1px `lineStrong` normally;
      - 2px `accent` when focused;
      - 2px `over` with an error.
    - It is at least 44 tall, with 12px inner padding.
    - Inside sits a `TextField(key: fieldKey, decoration: InputDecoration.collapsed(hintText: hint))`. A `prefix` (currency) shows in `ink2` before the text.
    - Text is `bodyAmount` when `money`, otherwise `item`.
    - Below it: the error in `caption` coloured `over`, or else the helper in `caption`.
    - Typed text is never masked.
  - Choices:
    - `class ChoiceOption<T> { const ChoiceOption(this.value, {required this.label, this.detail, this.key}); final T value; final String label; final String? detail; final Key? key; }`;
    - `class ChoiceSegments<T> extends StatelessWidget { const ChoiceSegments({super.key, required this.options, required this.value, required this.onChanged}); final ValueChanged<T> onChanged; }`.
    - Segments share the width equally, 8px apart, at least 44 tall.
    - Each segment shows `label` on top in `text.label` (uppercased), then `detail` in `item` when given. With no detail, the label shows in `button` style, not uppercased.
    - Selected: an `accentSoft` ground, a 2px `accent` side and `accent` text. Others: a `raised` ground, a 1px `lineStrong` side and a `keycap` 3px hard shadow.
    - A tap calls `onChanged` with `Haptic.selection`, only when the value changes. Each segment carries `option.key` and `Semantics(selected:, button: true)`.
  - Tree:
    - `class TreeItem { const TreeItem(this.text, {this.trailing, this.color}); final String text; final Widget? trailing; final Color? color; }`;
    - `class TreeList extends StatelessWidget { const TreeList({super.key, required this.items}); }`.
    - The connectors are a `CustomPainter` of 2px `lineStrong` rectangles: a stem plus a branch into each row, with the last branch closing like `└`.
    - Rows are `item` at 14px in `ink2` (or `color`). Text wraps; `trailing` is right-aligned.
  - Dialogs:
    - `Future<T?> showLucentDialog<T>(BuildContext context, {required WidgetBuilder builder})` wraps `showDialog` with `barrierColor: Colors.black54`;
    - `class LucentDialog extends StatelessWidget { const LucentDialog({super.key, required this.title, required this.content, this.actions = const [], this.leading}); final String title; final Widget content; final List<Widget> actions; final Widget? leading; }`.
    - The panel is a `Dialog` with a transparent background, holding a `HardShadow(offset: 6, notch: 4, color: keycap)` around a `surface` panel with a 1px `line` `PixelNotchBorder(notch: 4)`.
    - It has 24px padding, the `title` in `text.title`, then 24px, then `content` in a `SingleChildScrollView`, then 24px, then a row: `leading` on the left, then a spacer, then `actions` 8px apart.
    - Max width 480. It must fit at 320dp wide.
  - Tabs:
    - `class PixelTab { const PixelTab(this.glyph, this.label); }`;
    - `class PixelTabBar extends StatelessWidget { const PixelTabBar({super.key, required this.tabs, required this.index, required this.onChanged}); }`.
    - It sits on `surface` with a 1px `line` top. Each tab is a 24px icon over `text.label` (uppercased).
    - The current tab is `accent` with a 2px `accent` bar along its top; the others are `ink2`.
    - A change fires `Haptic.selection`. Each tab has `Semantics(selected:, button: true, label: label)`. Height is 64 plus the bottom safe area.
  - In `common.dart`: `class MaskedText extends StatelessWidget { const MaskedText(this.text, {super.key, required this.style, this.textAlign, this.maxLines}); }`.
    - It splits `text` on `hiddenAmount` (5 bullets) and on `'••%'`. Each run becomes a `WidgetSpan(alignment: PlaceholderAlignment.middle, child: PixelMask(chars: 5 or 2, style: style))`; plain parts stay `TextSpan`.
    - When the text contains a mask, `semanticsLabel` is the text with each run replaced by `'Amount hidden'`. Text with no sentinel renders as a plain `Text`.

- [ ] **Step 1: Write failing tests** in `test/controls_test.dart`:
  - Haptic capture: record `SystemChannels.platform` calls with `tester.binding.defaultBinaryMessenger.setMockMethodCallHandler`, then read `HapticFeedback.vibrate` and its argument string, for example `'HapticFeedbackType.lightImpact'`.
  - `keycap press drops and ticks`: on `LucentButton('Save', onPressed: …)`, a `tester.startGesture` down moves the label's `getTopLeft` down by 3 and records one `lightImpact`. Up fires `onPressed` once, and the label returns to its old position.
  - `disabled keycap is silent`: `LucentButton('Save', onPressed: null)`. A tap records no haptic. `tester.getSemantics(find.text('Save'))` matches `isEnabled: false` via `matchesSemantics(isButton: true, hasEnabledState: true, isEnabled: false, …)`.
  - `enter activates a focused keycap`: focus it with `Focus.of` / `FocusNode.requestFocus`, then `sendKeyEvent(LogicalKeyboardKey.enter)`. `onPressed` is called.
  - `medium haptic when asked`: `LucentButton('Save', haptic: Haptic.medium, …)` records `mediumImpact`.
  - `choice changes once with a selection click`: on `ChoiceSegments<int>` with two options and `value: 0`, tapping option 1 calls `onChanged(1)` once and records `selectionClick`. Tapping option 0, the selected one, does nothing.
  - `field label sits above the box`: with `LucentField(label: 'Name', fieldKey: Key('f'))`, the top of `find.text('NAME')` is less than the top of `find.byKey(Key('f'))`. With `error: 'Enter a name.'`, it shows that text and no helper.
  - `masked text swaps the sentinel`: `MaskedText('K ••••• of K ••••• spent')` finds 2 `PixelMask` widgets and no `'•'` in any `RichText` plain text. Its semantics label is `'K Amount hidden of K Amount hidden spent'`. `MaskedText('••%')` gives 1 `PixelMask` with `chars == 2`.
  - `no overflow at 320dp and 1.6x`: at `physicalSize = Size(320, 640)`, `dpr = 1` and `MediaQuery textScaler 1.6`, pump a `LucentDialog` with title `'Personal use · December 2026'`. Its content is a `ChoiceSegments` with details `'December 2026'` and `'December 2026 on'`; its actions are `LucentButton('Cancel', kind: ghost)` and `LucentButton('Save', kind: primary)`. `tester.takeException()` is null.
  - `tab bar selects with a click`: tapping the `'ENTRIES'` text in a 5-tab `PixelTabBar` calls `onChanged(1)` and records `selectionClick`.
  - `tree draws one row per item`: `TreeList(items: [TreeItem('Rent'), TreeItem('Food')])` finds both texts, and `find.byType(CustomPaint)` within it is non-empty.
- [ ] **Step 2: Run to verify failure.** Run `flutter test test/controls_test.dart`. Expected: compile errors.
- [ ] **Step 3: Implement** `lib/widgets/controls.dart` and `MaskedText` to the interfaces above, following `components/Button`, `TextField`, `Choice`, `Tag`, `Tree` and `NavBar` READMEs and `bundle.css`.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Controls kit: keycaps with haptics, field, choice, tag, tree, dialog, tab bar, masked text`.

---

### Task 4: Shell, Home, shared rows

**Files:**
- Modify:
  - `lib/screens/home_shell.dart`, `lib/screens/home.dart`;
  - `lib/widgets/common.dart`: `MoneyText`, `MonthTitle`, `BudgetRow`, `CategoryDot`, `Hairline`, `SectionTitle`, `EmptyState`, `GoalRow`. Delete `BudgetBar`.
  - `lib/widgets/budget_ring.dart`.
- Tests: `test/helpers.dart`, `test/app_smoke_test.dart`, `test/hide_amounts_test.dart`, `test/budget_display_test.dart`, `test/goal_test.dart`, and any other test whose finders name `NavigationBar`, `BudgetBar` or mixed-case tab and section labels. Create `test/home_look_test.dart`.

**Interfaces:**
- Consumes: Tasks 2 and 3.
- Produces:
  - `CategoryDot(category, {size = 8})` is now a square 8×8 swatch, with the name kept so callers don't change.
  - `SectionTitle(text, {trailing})` renders `text.label` uppercased, with 32px above it and 8px below, 16px side margin.
  - `MonthTitle` renders `text.title` in `ink`.
  - `EmptyState(message, {bool crystal = false})`: when `crystal`, it shows `PixelCrystal(cell: 2)` above the message.
  - `MoneyText` keeps its signature. When hidden, it renders the symbol, then `PixelMask(chars: 5, style: …)` in a `WidgetSpan`.
  - `BudgetRow` and `GoalRow` keep their signatures.
  - `HomeShell` uses `PixelTabBar` and `AddKeycap(tooltip: 'Add entry')`.
  - `Finder nav(String label)` in `test/helpers.dart` finds `label.toUpperCase()` under `PixelTabBar`.
  - `Finder field(String label)` in `test/helpers.dart` finds the `TextField` inside the `LucentField` whose label text is `label.toUpperCase()`. It returns `find.descendant(of: find.ancestor(of: find.text(label.toUpperCase()), matching: find.byType(LucentField)), matching: find.byType(TextField))`. Later tasks replace `find.widgetWithText(TextField, X)` with it.

- [ ] **Step 1: Update finders first.**
  - In `test/helpers.dart`, `nav()` looks under `PixelTabBar` for uppercase labels, and `field()` is added.
  - In the smoke, hide-amounts, budget-display and goal tests:
    - swap `find.byType(NavigationBar)` for `PixelTabBar`;
    - swap `find.byType(BudgetBar)` for `DitherBar`;
    - swap `find.text('Net')` and the section names for their uppercase form;
    - for masked money: `find.text('K •••••', findRichText: true)` becomes `find.byType(PixelMask)` with `findsWidgets`, and `find.text('••%')` likewise.
  - Write `test/home_look_test.dart`:
    - `eye toggle ticks and masks`: after `onboard`, an income entry and a budget, tapping `Key('toggle-amounts')` records `lightImpact`. `find.byType(PixelMask)` finds widgets. Collect the plain text of every `RichText` under `HomeScreen` and drop the month title; none of it contains a digit.
    - `goal reached glints once`: set a goal that the entered income already meets. `find.byKey(Key('crystal-glint'))` finds one widget. After `pump(1s)`, then going to Entries and back to Home, it finds none, and one `mediumImpact` was recorded in total.
    - `home fits 320dp at 1.6x`: at `Size(320, 640)`, dpr 1, with a 1.6 text scale and 3 budgets, `takeException()` is null.
- [ ] **Step 2: Run to verify failure.** Run `flutter test`. Expected: failures in the changed and new tests.
- [ ] **Step 3: Implement.** Follow `components/HomeScreen/preview.html`, `BudgetRow`, `NavBar`, `Amount`, `DitherBar` and `PixelCrystal`.
  - Home:
    - Top bar: `MonthTitle`, and on the right `IconKeycap(eye/eyeOff, key: Key('toggle-amounts'), tooltip: same as now)`.
    - `NET` label, then the display `MoneyText`.
    - `IN` / `OUT` figures with labels; income is `accent` with `+`.
    - `SAVINGS GOAL` section. Its trailing text shows `saved / target` via `MaskedText`.
    - `GoalRow` is a thick (12px) `DitherBar` with its percent in `label`, coloured by `meterColor`, and the caption under it.
    - With no goal: the caption "No savings goal yet. A fixed amount or a share of income each month." and `LucentButton('Set goal')`.
    - `BUDGETS` section with `BudgetRow`s and hairlines inset 16.
  - Rows:
    - `BudgetRow` follows `components/BudgetRow/README.md`. The bar spans from name to edge under the row, with the percent `shownPercent(s, pct)` via `MaskedText` in `label`, coloured like the bar.
    - Under 80% the right-hand text is `ink`; from 80% to 100% it is `caution`; past 100% it is `over` "Over by …".
    - `showBar: false` hides the bar and percent.
  - Glint: add `DateTime? glintedMonth` to `AppStore`, kept in memory only (not saved, no notify). When `goalProgress.reached` and `glintedMonth != month`, show `PixelCrystal(cell: 2, glint: true)` beside "Goal reached", fire `Haptic.medium` once (post-frame), and set `glintedMonth = month`. Otherwise the crystal shows still. Don't use a static: tests share an isolate.
  - `BudgetRing` gets butt caps, the new tokens and type, and square 2px gaps.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Revamp the shell, Home and budget rows`.

---

### Task 5: Amount dialog, Plan, Budgets

**Files:**
- Modify: `lib/screens/amount_editor.dart`, `lib/screens/plan.dart`, `lib/screens/budgets.dart`
- Tests:
  - `test/plan_split_dialog_test.dart`, `test/plan_dialogs_test.dart`, `test/plan_screen_test.dart`, `test/plan_parts_test.dart`, `test/category_limit_test.dart` (finders only);
  - create `test/amount_dialog_look_test.dart`.

**Interfaces:**
- Consumes: `LucentDialog`, `showLucentDialog`, `LucentField`, `ChoiceSegments`, `LucentButton`, `IconKeycap`, `TreeList`, `TreeItem`, `Tag`, `MaskedText`, `fireHaptic`, and `field()` from helpers.
- Produces: no new public API. `showAmountEditor` and `laterChangeNote` keep their signatures.

- [ ] **Step 1: Update finders, then write the new tests.**
  - `find.byType(AlertDialog)` becomes `LucentDialog`.
  - `find.widgetWithText(FilledButton, 'Save')` becomes `LucentButton`.
  - `find.widgetWithText(TextField, 'Name')` becomes `field('Name')`.
  - Keys stay. `only-month` and `usual-from` move to `ChoiceOption.key`, so the tests' taps on them still work.
  - `test/amount_dialog_look_test.dart` (open the dialog from Plan for an expense category):
    - `blocks are 24 apart`: the gap from the bottom of the amount `LucentField` to the top of the `ChoiceSegments` is 24.
    - `part rows are 12 apart`: after two `add-part` taps, the vertical gap between the `part-name-0` box and the `part-name-1` box (label included) is 12.
    - `split header shows the remainder`:
      - Amount 100000 with one part of 30000 shows `find.text('SPLIT')` and the `split-remainder` text `'Not split yet K 70,000'`, in `ink2`.
      - Parts totalling 100000 show `'Fully split'` in `accent`.
      - 110000 shows `'Over by K 10,000'` in `over`.
    - `split hidden while empty`: with the amount field empty, there is no `'SPLIT'` and no `add-part`.
    - `bad part blocks save with a heavy tick`: a part with an amount but no name, then a Save tap, records `heavyImpact`. The dialog stays open and the name error shows under the name field.
    - `good save ticks medium`: a valid amount, then Save, records `mediumImpact` and closes the dialog.
    - `amount field has focus on open`: `FocusManager.instance.primaryFocus` belongs to the `amount-field` `TextField`'s `EditableText`.
    - `dialog fits 320dp at 1.6x with 3 parts`: no exception.
    - `plan arrows disabled at the ends`: on the current month, `Previous month` is disabled (semantics `isEnabled: false`), and a tap records no haptic.
    - `plan tree masks`: with amounts hidden and a category with 2 parts, Plan shows the `TreeList` with 2 rows plus `PixelMask`s, and no digit runs other than the month year.
- [ ] **Step 2: Run to verify failure.** Run `flutter test`. Expected: the new and changed tests fail.
- [ ] **Step 3: Implement.**
  - The amount dialog follows `components/AmountDialog/README.md` exactly, in this order with 24px between blocks:
    1. The title.
    2. `LucentField(fieldKey: Key('amount-field'), label: income ? 'Expected income' : 'Limit', helper: 'Leave empty for none.', prefix: currency, money: true, autofocus: true)`.
    3. `ChoiceSegments<bool>`:
       - `ChoiceOption(false, key: Key('only-month'), label: 'Only', detail: label)`;
       - `ChoiceOption(true, key: Key('usual-from'), label: 'Usual from', detail: '$label on')`.
       - The later-change note shows as `caption` under it when usual is selected.
    4. The split block, when the amount is non-empty:
       - a `Hairline(indent: 0)`, then 16px;
       - a header row with `text.label` `'SPLIT'` on the left and the remainder text (`Key('split-remainder')`) on the right, through `MaskedText`. The exact copy:
         - `'Not split yet ${money}'` in `ink2`;
         - `'Fully split'` in `accent`;
         - `'Over by ${money}'` in `over`.
         - With no parts, show nothing on the right.
       - 12px, then the part rows 12px apart: `LucentField(label: 'Name', fieldKey: Key('part-name-$i'))` expanded, 8px, `LucentField(label: 'Amount', fieldKey: Key('part-amount-$i'), money: true)` at 128 wide, 4px, `IconKeycap(PixelIcons.close, key: Key('remove-part-$i'), tooltip: 'Remove part')` aligned to the box (top padding = label height + 8).
       - 12px, then `LucentButton('Add a part', key: Key('add-part'), kind: ghost, icon: PixelIcons.plus)`.
    5. Actions: `leading` is `LucentButton('Use usual (…)', kind: ghost)` when `own`. Then `LucentButton('Cancel', kind: ghost)` and `LucentButton('Save', kind: primary, haptic: Haptic.none)`.
  - `save()` calls `fireHaptic(Haptic.heavy)` when it sets an error, and `fireHaptic(Haptic.medium)` when it writes.
  - Plan:
    - The top bar is the `title` "Plan" with a ghost back `IconKeycap(chevronLeft, tooltip: 'Back')`. Use the `Scaffold`'s `AppBar` with `leading` set to it and no other Material back button.
    - Month switcher: neutral `IconKeycap`s (`Previous month` / `Next month`, `Haptic.selection`) around `text.title`.
    - Sections use `SectionTitle`.
    - Each row: the swatch, the name in `item`, then on the right the amount (`bodyAmount`) or `'—'`, and under it `Tag('This month', kind: month)` or `Tag('Usual')`.
    - Under a row with parts, show a `TreeList` of every part (`name`, amount via `MaskedText`), plus a remainder item: `'not split yet …'` in `ink3`, or `'over by …'` in `over`. There is none when fully split. Drop the old caption.
    - Totals: label rows in `item`, values in `bodyAmount`, keys kept. The goal line uses the new type.
  - Budgets screen: rows use the new `BudgetRow`. "Plan ahead" (`Key('plan-ahead')`) is a row with `item` text, a caption, and a `chevronRight` `PixelIcon`.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Re-spaced amount dialog; Plan tree; Budgets`.

---

### Task 6: Entries, entry form, category and goal editors

**Files:**
- Modify: `lib/screens/transactions.dart`, `lib/screens/entry_form.dart`, `lib/screens/category_editor.dart`, `lib/screens/goal_editor.dart`
- Tests: `test/income_entry_test.dart`, `test/goal_test.dart`, `test/category_limit_test.dart` and others (finders only). Create `test/forms_look_test.dart`.

**Interfaces:**
- Consumes: the Task 3 kit and `field()`.
- Produces: no new public API.

- [ ] **Step 1: Update finders and write tests.**
  - `SegmentedButton<Kind>` becomes `ChoiceSegments<Kind>`, `AlertDialog` becomes `LucentDialog`, and `SnackBar` stays.
  - `test/forms_look_test.dart`:
    - `entry kind is a choice`: the entry form shows `ChoiceSegments<Kind>` with `'Expense'` and `'Income'`. Tapping Income records `selectionClick`.
    - `category chips are keycaps`: each category in the form is a `Keycap`, and the selected one carries `Semantics(selected: true)`.
    - `archive is a choice`: editing an existing category shows `ChoiceSegments<bool>` with `'Active'` / `'Archived'`. Selecting Archived and saving archives it (the store's category has `archived == true`).
    - `blocked save ticks heavy`: saving an entry with no amount records `heavyImpact` and shows the existing error copy.
- [ ] **Step 2: Run to verify failure.** Run `flutter test`. Expected: the new and changed tests fail.
- [ ] **Step 3: Implement.**
  - Entries list:
    - Day groups under `SectionTitle` with the date "Tue, 29 Sep".
    - Rows: the swatch, the category in `item`, the note in `caption`, and the amount on the right in `bodyAmount` (income `accent` with `+`), with hairlines.
    - Empty list: `EmptyState(…, crystal: true)` with the existing copy.
  - Entry form:
    - `AppBar` title in `title`. Back is `IconKeycap(chevronLeft, tooltip: 'Back')`; delete is `IconKeycap(PixelIcons.trash, tooltip: 'Delete')`.
    - `ChoiceSegments<Kind>` (labels `'Expense'`, `'Income'`, no detail).
    - The amount `LucentField(money: true, label: 'Amount')`.
    - Categories: a `Wrap` of 8px-spaced neutral `Keycap`s with swatch and name. The selected one is an `accentSoft` face with a 2px `accent` side (give `Keycap` an optional `selected` flag that does this). Adding a category is a ghost `LucentButton('Add category', icon: plus)`, keeping its tooltip or key.
    - Date: a neutral `LucentButton` with the `calendar` icon and the date text.
    - Note: `LucentField(label: 'Note')`.
    - Save: an expanded primary `LucentButton` with `Haptic.none`, with medium and heavy fired in `_save` as in Task 5.
    - The snack bars keep their copy.
  - Category editor: a `LucentDialog`.
    - `ChoiceSegments<Kind>`, a `LucentField('Name')`, the colour swatches as 8 square selectable 32×32 cells (selected: 2px `ink` outline), and the limit `LucentField` (`fieldKey: Key('category-limit')`).
    - The `SwitchListTile` becomes `ChoiceSegments<bool>` with `ChoiceOption(false, label: 'Active')` and `ChoiceOption(true, label: 'Archived')`, plus the existing caption "Hidden when adding entries".
    - Delete is a ghost button in `leading`.
  - Goal editor: a `LucentDialog`.
    - `ChoiceSegments<GoalKind>` (`'Amount'` / `'Share of income'`, keeping the existing labels if they differ).
    - The `LucentField` keeps `fieldKey: Key('goal-value')`.
    - The existing Remove/Cancel/Save become ghost/ghost/primary.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Revamp entries, entry form, category and goal editors`.

---

### Task 7: History, Settings, Categories, Onboarding, Licences

**Files:**
- Modify: `lib/screens/history.dart`, `lib/screens/settings.dart`, `lib/screens/onboarding.dart`, `lib/screens/licenses.dart`, `lib/theme.dart` (drop the now-unused Material button, segmented, chip and FAB themes)
- Tests: `test/history_test.dart`, `test/licenses_test.dart`, `test/budget_display_test.dart`, `test/helpers.dart` (`onboard`) and others (finders only). Create `test/no_material_icons_test.dart`.

**Interfaces:**
- Consumes: the Task 3 kit, `PixelCrystal`, `EmptyState`.
- Produces: no new public API.

- [ ] **Step 1: Write the failing test** `test/no_material_icons_test.dart`, named `lib uses no Material icons or buttons`. It reads every `.dart` file under `lib/` and expects none to contain `Icons.`, `FilledButton`, `TextButton`, `OutlinedButton`, `IconButton`, `SegmentedButton`, `FloatingActionButton`, `NavigationBar`, `RadioListTile`, `SwitchListTile`, `ChoiceChip`, `ActionChip` or `AlertDialog`. Update the remaining finders.
- [ ] **Step 2: Run to verify failure.** Run `flutter test test/no_material_icons_test.dart`. Expected: FAIL, listing the files.
- [ ] **Step 3: Implement.**
  - History: the month list.
    - Rows: the month in `item`, the net in `bodyAmount`, an in/out caption, and `chevronRight`.
    - Month detail: an `AppBar` with an `IconKeycap` back, `headline-amount` totals, and budget rows as on Home.
  - Settings:
    - Sections under `SectionTitle`. Each setting is a row with the name in `item` and its value or control.
    - Currency and decimals: a `ChoiceSegments<int>` for decimals.
    - Theme: `ChoiceSegments<ThemeMode>` with `'System'`, `'Light'` and `'Dark'`.
    - Budget display: `ChoiceSegments<BudgetDisplay>` with the existing labels.
    - Reset or delete confirmations go in a `LucentDialog`. The destructive action is a primary keycap that keeps its copy.
    - An About row with `PixelCrystal(cell: 2)`, the app name in `pixelDisplay`, and the version.
    - The Categories screen: rows with swatch, name and `Tag('Archived', kind: archived)`. Add is an `AddKeycap(tooltip: 'Add category')`, and the inline add uses a ghost `LucentButton`.
  - Onboarding:
    - `PixelCrystal(cell: 6)` on the first page, with `'LUCENT'` in `pixelDisplay` and the existing copy in `body`.
    - Buttons are expanded primary `LucentButton`s with the existing labels.
    - The step selector is a `ChoiceSegments<int>`, and back is `IconKeycap(chevronLeft, tooltip: 'Back')`.
  - Licences: rows in `item` with types as `Tag`s. Expand and collapse use `chevronRight` rotated, or `chevronLeft`/`chevronRight`; no Material icons.
  - Theme cleanup: remove the Material button, segmented, chip, navigation and FAB themes from `buildTheme`.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass.
- [ ] **Step 5: Commit** with the message `Revamp history, settings, onboarding and licences; no Material icons left`.

---

### Task 8: Screenshots, docs, release 0.7.0

**Files:**
- Create: `tool/screenshots_test.dart`
- Modify: `docs/SPEC.md` §5, `README.md`, `pubspec.yaml` (`version: 0.7.0+7`), `lib/version.dart` if it hard-codes the version.

**Interfaces:**
- Consumes: everything. `openApp` and `onboard` from `test/helpers.dart` (import `'../test/helpers.dart'`).
- Produces: PNG files in `build/screenshots/{dark,light}-{home,entries,budgets,plan,amount-dialog,history,settings,onboarding}.png`.

- [ ] **Step 1: Write `tool/screenshots_test.dart`.**
  - In `setUpAll`, load the real fonts with `FontLoader` from the asset files under `assets/fonts/` (`Geist`, `Geist Mono`, `Departure Mono`).
  - For each theme, set the theme mode on the store and walk the app. Seed sample data: 3 budgets (65%, 84%, 105%), income, a goal, and a category with 2 parts next month.
  - For each screen, capture `find.byType(MaterialApp)` with `RenderRepaintBoundary.toImage(pixelRatio: 2)` inside `tester.runAsync`, and write it to `build/screenshots/<theme>-<screen>.png`.
  - Phone size is 412×915 logical.
  - It is not under `test/`, so the normal `flutter test` never runs it.
- [ ] **Step 2: Run** `flutter test tool/screenshots_test.dart`. Expected: PASS, with 16 PNGs in `build/screenshots/`.
- [ ] **Step 3: Docs.**
  - `docs/SPEC.md` §5 becomes a short pointer to `docs/design-system/`: themes, accent, fonts, keycaps, haptics, motion, and the hidden-amount mask, one line each.
  - The README gets a 0.7.0 entry: "New look: Fluorite on Obsidian and Quartz, pixel details, keycaps you can feel."
  - The version becomes `0.7.0+7`.
- [ ] **Step 4: Verify.** Run `flutter analyze && flutter test`. Expected: clean, all pass. `licenses_test` checks that the version matches.
- [ ] **Step 5: Commit** with the message `Version 0.7.0+7; screenshots tool; design docs`.
