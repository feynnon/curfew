# curfew Eclipse

curfew locks a Mac at night so its owner puts it away. Eclipse is its look: black, one ring, few words. The design is minimal because the product's job is to be left alone.

## Principles

- **Black is the material.** One background, `ground`, everywhere. No cards, glass, gradients or second surfaces. Hierarchy comes from text shade only: `ink`, `ink-muted`, `ink-dim`.
- **One motif: the ring.** A 24-hour dial with arcs for blocks and a dot for now. It appears in the menu-bar icon, the popover and the lock screen. Nothing else is decorative.
- **One typeface.** Host Grotesk, light at large sizes. No italics. Tabular figures for every time. JetBrains Mono only in the CLI.
- **Keyboard first.** The lock screen has no buttons; unlocking early means typing. The popover works with arrows and Return.
- **Little UI.** The visible app is the lock screen, the menu-bar popover and notifications. Everything else (blocks, rules, history) is the CLI and agents.

## Voice

Calm and general, as for a thousand users. Short statements of fact, no exclamation marks, no emoji, no guilt, no jokes.

- Vocabulary: **Block** (a time span), **Nachtruhe** (the default block), **Sperren**, **Vorzeitig entsperren**, **Strikt** (no way out), **Verschärfen** (make stricter, applies now), **Lockern** (applies after the block).
- Do: „Gesperrt bis 06:00“. Don't: „Du hast es fast geschafft!“

## Using this system

One theme, Eclipse. Colours are tokens; text shades are meant for the black ground only. Spacing is a 4px scale, radii are only pills and the 22px window. The only shadow is `shadow-window`, for the popover. Ring geometry: the `stroke-*` tokens and the Ring component's README. Components are static references, not a code bundle: the app is native (AppKit), so these previews are the spec it is built from.
