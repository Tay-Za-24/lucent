# TextField

A `surface` box with a 1px `line-strong` edge and a `notch-1` square notch; 44px tall, 12px inside padding, text in Geist Mono 15.

- The label sits **above** the box in `label` (pixel, uppercase), 8px gap. No floating labels: they collided with headings in the old split dialog.
- Money fields show the currency symbol inside the box in `ink-2` before the digits. Typed digits are never masked, even with amounts hidden.
- Focus: the edge becomes 2px `accent`. Error: 2px `over` edge and the message below in `over`, in plain words that say how to fix it.
- Helper text below in `caption` `ink-2`.
- Stacked fields are 12px apart (`space-3`); field groups 24px (`space-5`).
