# Popover

The menu-bar window: the whole visible app. 380px wide, `radius-window`, `shadow-window`, `ground` fill, 24px padding. Top to bottom: the ring (340px), the blocks as rows, two buttons.

- Each row: a 14×3px swatch (`ink` for the next block, `ink-dim` for others), the name, the time right-aligned in `ink-muted`.
- An inactive block reads „aus“, never a toggle.
- Everything else (adding blocks, rules, history) happens in the CLI or through an agent. The popover only shows status and offers „Jetzt sperren“.
- The menu-bar icon is a 16px ring with a quarter arc.
