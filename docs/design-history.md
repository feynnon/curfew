# How the design came about

The rounds up to the look of today, newest first. The rules that came out of them
are in [design.md](design.md).

Canvas: https://claude.ai/artifact/Jo8P3iUDzvQyhkBiL3PLKh

## One line of colour (2026-12-30)
With the icon in the colours of the low sun the black and white app looked like someone else's. Four looks, in `design/style/` and on the canvas, page "Design-Sprache zum Logo":
1. **The gate** (recommended): the icon's gate as a window in the app, with a sun that sinks by day.
2. **The sun:** the ring becomes a full disc.
3. **One line of colour** (picked, built): all stays black and thin, only the ring's line has the sun's gold and amber. The floor and the door while typing are that line, too.
4. **Poster:** large fields of colour, large type.

In the same round the notice stopped being a pill: "so round" didn't go with the menu. Four shapes, in `design/notice/` and on the canvas, page "Mitteilung":
1. **Like a macOS notification** (recommended, built): 64 high, corners of 16, a larger ring where the icon would be. Buttons everywhere went from capsules to corners of 8 with it.
2. **Button below:** always the same width, but it jumps in height at the end.
3. **Edge:** hard corners, attached to the screen's edge.
4. **A line instead of the ring:** flat, but without the one motif.

And the icon went from dusk colours to orange with a cream sun, because it is mostly seen at 14 to 20 pixels (docs/research/2026-12-28-app-icon.md).

## The door while typing (2026-12-29)
The owner's idea: whoever types to get out early pushes against a door that someone holds shut from the other side. Four drafts, in `design/door` and on the canvas, page "Tür beim Abtippen":
1. **From the side** (picked, built): the ring becomes the person's head, the count becomes the floor, and the effort grows until there is no floor left.
2. **The gap:** light in a door's gap, first a foot, then more. The brightest one, and it makes you want to see the rest.
3. **Revolving door:** from above, the ring stays. Takes a moment to understand.
4. **Light under the door:** the screen is the door, two shadows of feet. The quiet one.
It breaks "one ring, no pictures" on purpose, in this one place; design.md, "Typing", has the rule that replaced it. In the same round the key between words went: a word ends with its last letter.

## Polish before going public (2026-12-28)
Every state photographed in the real app and held against the design system. What was off, measured:
- The approved lock screen had a ring, the built one had none.
- Hints and sentences stood in `ink-dim`: 3:1. Everything to read has 6:1 now.
- Two kinds of time looked the same: "3:18" was minutes and seconds in the pill, "7:42" hours and minutes in the menu. Durations have units now, only a time of day has a colon.
- "Gesperrt bis 06:00" was untrue when the screen is free earlier, for agents. It is now "Nachtruhe bis 06:00", which is true and invites nobody back at 23:30.
- The lock screen came at once, and brighter for a moment, because the dimming left before the black was there.
- The Chrome half had its own look: white and dark cards, green, red, system font.
- The Chrome half's stylesheets had 47 different colours, the app 11 more by hand. They come from tokens.json now, and a check fails if a stray one comes back.
Four versions of the resting lock screen are on the canvas, page "Sperrbildschirm: Ring": ring around the words (picked 2026-12-29, built), 24 h dial, horizon, small ring at the top.

## Dusk (2026-12-30)
The owner liked how the soft, reddish language of thecurfew.app says evening. Only that idea was taken, not its half sun. Four versions, in `design/dusk/` and on the canvas, page "Abenddämmerung":
1. **Horizon** (recommended, picked): a red glow along the bottom edge, the night from the top. The draft began 30 minutes before; the owner wanted it only in the last five.
2. **Only the pill:** it sinks from brick red to black. Quietest, but gone with the pill's ×.
3. **Red light:** even red over everything. Colours are wrong for ten minutes, grey text falls to 3.6:1.
4. **Eclipse:** the light closes to a circle that becomes the lock's ring. Impressive rather than sleepy.

## Design system Eclipse (2026-12-25)
The owner approved the dial window. Built from it and the Eclipse lock screen: https://claude.ai/artifact/61JDb2JAXixvBmj8bjjdRu, with a copy in `docs/design-system/` (tokens.json, README, component specs).

## Eclipse window (2026-12-25)
Feedback: Eclipse is close, but the window could be prettier. Four variants:
1. **Dial** (recommended): a 24 h ring with each block as an arc and a dot for now. The countdown sits in the middle, and the menu-bar icon is the same ring.
2. **Ring per block:** concentric rings.
3. **Large window:** the ring with drag handles, plus quiet rows of values.
4. **Tonight:** a vertical agenda (notice, lock, strict, free again).

## Round 3 (2026-12-25, minimal)
Feedback: from round 2 only the rough idea of the lock screen (calm, one statement, the unlock quietly at the edge). The rest of the style didn't appeal, and there was too much italic in Lullaby. He is a minimalist at heart and wants it "more unusual, NEWER".
Rules: no italics, no cards or glass, one typeface per direction, the unlock is keyboard-first ("just start typing", no field).
- **Eclipse** (recommended): pure black, a single 1 px ring (night progress, then word progress). Words to type appear one at a time in the middle. Host Grotesk.
- **Rotlicht**: at night the screen shows only red light (easy on the eyes and on melatonin). During the day the app is plain black and white. The CLI sits in the shell prompt. Familjen Grotesk.
- **Horizont**: one horizontal line from 22:00 to 06:00 with a dot for "now". The words run along the line. Each block in the app is a 24 h line. Schibsted Grotesk.
- **Farbfeld**: one flat colour field per block that gets darker as the night goes on. Typing brings light back. Onest.

## Round 2 (2026-12-25, "fresher, more 2028")
References: Apple Liquid Glass gallery (https://developer.apple.com/design/new-design-gallery-2026), the new Raycast for Liquid Glass (https://www.raycast.com/blog/the-new-raycast), Opal (ADA finalist 2025, https://opalapp.com/blog/apple-design-award-finalist), type-first layouts, hardware aesthetics.

Four directions, each shown on the lock screen, the window and the CLI:
- **Frost** (recommended): Liquid Glass over the frozen desktop. The words to type are frosted and thaw as you go. Funnel Display + Geist, ice blue #A9DBFF on night blue.
- **Ink**: type-first. Huge condensed Bricolage Grotesque on cobalt #2433E6, outlined words fill in as you type, and the CLI takes whole sentences.
- **Device**: a hardware panel. Doto dot-matrix clock, 400 cells (one per word), a 24 h rotary dial, signal yellow #F2D20E.
- **Lullaby**: sleep first. The moon, "sleep still possible", a chart of nights, Instrument Serif. The CLI shows how an agent drives curfew over MCP.

## Copy (2026-12-25)
Feedback: the copy was awful. Write it as if the app were for 1000 users: general and calm, nothing personal. The favourite direction is **Lullaby**. The real copy is on the board "Lullaby · Texte in der App": notifications, lock-screen states, notices and errors, first start.
Rules: say what applies right now and what happens next. No reproach, no jokes, no personal details. Terms: "Vorzeitig entsperren", "Strikt", "Verschärfen", "Block".

## Round 1
A dark UI with amber. Too generic, and the brief asked for something fresher.
