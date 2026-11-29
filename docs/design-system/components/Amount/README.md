# Amount

Every amount is set in Geist Mono with tabular figures, so digits line up and don't jitter while typing.

- **Roles**: `display-amount` (one per screen: Net, the amount being typed), `headline-amount` (Left this month, History totals), `body-amount` (rows, In/Out, parts).
- **Symbol**: the currency symbol sits before the number in `ink-2`; at display and headline size it shrinks to about 60%. A true minus (U+2212) goes before the symbol: `−K 36,200`.
- **Colour**: amounts are `ink`. Income gets a `+` and `accent`. Over-limit text is `over`. Negative Net stays `ink`.
- **Hidden**: when amounts are hidden, the digits and sign are replaced by a dithered pixel block (`ink-2` checkerboard about 5 characters wide), the symbol stays. Percentages of money become a 2-character block. Screen readers hear "Amount hidden". Text fields being typed in are never masked.
- Never truncate an amount; scale the display figure down to fit (FittedBox) instead.

**In the app**: `MoneyText` and `shownMoney` keep their jobs; the mask becomes a `PixelMask` widget (inline `WidgetSpan`) instead of bullet characters.
