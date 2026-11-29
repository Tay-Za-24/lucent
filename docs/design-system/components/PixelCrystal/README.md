# PixelCrystal

The Lucent crystal redrawn as a 15×17 pixel sprite: a `line-strong` rim around an `ink-2` body with the logo's hollow core.

- Where: onboarding (large, 90px), empty states (48px), the Goal reached moment on Home, and the About row in Settings (32px).
- **The glint**: when the month's savings goal is first reached, a 4-point `accent` sparkle blinks once at the crystal's shoulder (900ms, 4 hard frames). It plays once per month, never loops, and fires `HapticFeedback.mediumImpact()`. With reduced motion, the sparkle shows still for a moment and fades without movement.
- Draw it at whole multiples of its grid (2×, 3×, 6×) so every cell lands on whole pixels.

The full logo (the smooth crystal on obsidian) stays the app icon; the sprite is for inside the app.
