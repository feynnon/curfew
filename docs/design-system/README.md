# Momban Eclipse

Momban locks a Mac at night so its owner puts it away. Eclipse is its look: black, one ring in the colours of the low sun, few words. The design is minimal because the product's job is to be left alone.

The rules with their reasons are in `docs/design.md` of the repository, with pictures in `docs/guide/`. This folder holds the values (`tokens.json`) and the parts.

## Principles

- **Black is the material.** One background, `ground`, everywhere, also inside a white web page. No cards, no glass. One line has a colour, the ring's: gold (`sun-high`) at the top, amber (`sun-low`) at the foot. The only other hue is the dusk, the light over the screen in the last five minutes before the lock. Hierarchy comes from size and two greys: `ink` for what matters now, `ink-muted` for everything else there is to read. `ink-dim` is not for reading.
- **One motif: the ring.** It says how much of something is over: the countdown, the night, the words, the day's budget. In the menu it is a 24-hour dial with a dot for now. Nothing else is decorative. While someone types to unlock early, its line becomes a person who holds a door shut.
- **One typeface.** Host Grotesk, light from 36 up. No italics, no bold. JetBrains Mono only in the CLI.
- **A colon is a time of day.** Durations have units: "7 h 42 min", "3 min 17 s".
- **Keyboard first.** The lock screen has no buttons; unlocking early means typing.
- **Little UI.** Notice (Pill), menu, lock screen, and the notices in Chrome. Settings belong to the CLI and agents.

## Voice

Calm and general, as for a thousand users. Short statements of fact, no exclamation marks, no emoji, no guilt, no jokes.

- Vocabulary: **Nachtruhe** (the time from start to end), **Sperre, gesperrt** (the black screen), **vorzeitig entsperren** (typing the words), **verschärfen** (stricter, applies now), **lockern** (looser, applies after 24 hours).
- Do: „Nachtruhe bis 06:00“. Don't: „Du hast es fast geschafft!“

## Using this system

Two themes: Eclipse, and Eclipse with more contrast for people who ask their system for it. `scripts/tokens.py` turns `tokens.json` into Swift and checks every contrast. Spacing is a 4px scale, corners grow with the thing (8 button, 16 notice, 22 menu), the only shadow is `shadow-window`. Components are static references, not a code bundle: the app is native (AppKit and SwiftUI), the Chrome half plain CSS.
