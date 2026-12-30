# Design guide

Read this before you change how Momban looks, moves or speaks. The same guide with
pictures, in German: [`guide/momban-design-guide.html`](guide/momban-design-guide.html).
How it came about: [design-history.md](design-history.md).

## Character

Momban ends the day. Its look is called Eclipse: black, one thin ring, few words.

1. **It gets out of the way.** A good screen at night is one you don't want to look at.
   If something can be left out, leave it out.
2. **It states facts.** What applies now, until when, what happens next. Its words don't
   praise, blame, joke or persuade. There is one wink, and it is a picture: the door you
   meet while typing.
3. **It tells the truth.** No way out is hidden, none is advertised. A button that does
   nothing doesn't exist.

✓ "Nachtruhe bis 06:00"
✗ "Noch wach? Dein Schlaf-Score leidet!"

## Colour

[`design-system/tokens.json`](design-system/tokens.json) is the only source for colours,
type, sizes and times. `scripts/tokens.py` writes `Sources/App/Tokens.swift` from it.
Use the names, never a value.

| Token | For | On black |
|---|---|---|
| `ground` | every surface; there is no second one | |
| `ink` | what matters now: headline, typed letters, the arc, the one filled button | 18:1 |
| `ink-muted` | everything else there is to read, in any size | 6:1 |
| `ink-dim` | not for reading: the word already typed, a disabled button | 3:1 |
| `line`, `hairline`, `track`, `press` | borders, outlines, the empty ring, under the pointer | |

- Text has 4.5:1 or more. `scripts/tokens.py --check` measures every pair and is part of
  the merge gate; add a pair when a colour gets a new ground.
- There is no hue, with two exceptions: the app's icon (see Icon) and the dusk, the light
  over the screen in the last five minutes before the lock (see Dusk). `dusk-glow`, `dusk-red` and `dusk-wine` exist only
  there: never in the closed lock, the pill, the menu, text or Chrome.
- States are told in words and by the ring, never by a colour.
- macOS "Increase contrast" and `prefers-contrast` in Chrome switch to the second theme.

✓ a hint in `ink-muted`
✗ a hint in `ink-dim`, "because it's unimportant"; green for free, red for locked; a pill in
the dusk's red

## Type

Host Grotesk, also in Chrome. Large sizes are light (300), the rest is 400. No italics,
no bold, no capitals for emphasis. Eight styles, all in tokens.json: `word` 104,
`display` 64, `time` 40, `word-side` 36, `title` 20, `body` 15, `caption` 13, `label` 11.
Nothing to read is smaller than `caption`; `label` is only for the hours on the dial.
One `display` per screen. JetBrains Mono belongs to the terminal.

✓ number large, unit small: 7 h 42 min
✗ a second typeface "for the numbers"; 11 for a sentence

## Times

- **A colon means time of day, always.** 21:45, 06:00.
- **A duration has units.** "7 h 42 min", "28 min". Seconds only in the last five
  minutes: "3 min 17 s". The menu bar and the menu never show seconds above a minute.
- Round up, so nothing says 0 while there is still time.

✓ "Nachtruhe in 28 min"
✗ "Nachtruhe in 28:00", "7:42 bis zur Nachtruhe"

## Space

Steps of 4: 4, 8, 12, 16, 24, 32, 48, 64. A screen breathes, a control is tight. Corners
are round (pill, buttons) or 22 (the menu); the lock screen has none. Hierarchy comes
from size and grey, not from boxes: no cards, glass, gradients or shadows. The dusk is made
of two gradients, and nothing else is.

Text gives everything its size. A third longer or shorter must not break anything:
the pill grows, the menu's buttons go below each other, the lock's headline shrinks to
stay inside its ring.

## The ring

The one motif. It always answers "how much of it is over?" and fills clockwise from the
top. Nothing is decoration, and nothing else is round without being a button. Only while
someone types does its line become something else: a floor, a door and a person (see Typing).

| Where | What fills it | Size |
|---|---|---|
| pill | the time until the lock | 22 |
| lock screen, notice in Chrome | the night | 460, at most half the screen's height |
| popup in Chrome | the day's budget for the feed | 232 |
| menu | **a dial instead:** 24 hours, midnight on top, the night as an arc, a dot for now | 232 |

Track 1.5, arc 3 (2.5 in the pill), round ends. One ring per screen.

✓ a dot for now on the dial
✗ a dot on a ring that shows progress; two rings in each other; a spinning ring

## Pill

Top right, above everything, never in the way: it takes no focus, its × hides it until
the next reminder (10, 5 and 1 minute left). Two lines: what happens and when, then one
short remark. At most one button ("+5 Minuten", only when it works).

If the lock waits because someone has just logged in, the pill says so: "Gesperrt wird
in 1 min 35 s". It never stands at zero.

## Menu

320 wide: the dial with the time left, up to three rows, waiting changes with their
date, one filled button. The first button is the one that is likelier now. The menu
shows and locks; settings are for `momban set` and agents, and it says so.
Esc closes it.

✓ "Beginn 22:30 · ab Di. 14:01"
✗ toggles, sliders, a settings window

## Dusk

It gets evening on the screen before it gets black. Five minutes before the lock a red glow
begins along the bottom edge, unseen at first, while the night comes down from the top. In
the last minute the night sinks to the horizon, and the red strip is the last thing to go out,
on the black of the lock. It makes tired instead of warning.

- It begins at nothing and never jumps: nobody should be able to say when it started.
  After "+5 Minuten" it fades and begins again five minutes before the new time.
- Until the last minute work stays readable: 4.5:1 or more in the upper two thirds, also for
  grey text in a terminal. Only what lies at the very bottom takes on colour.
- Only red and dark. An app that warms the screen at night takes away blue, and violet turns
  brown under it.
- Every click goes through it, and macOS's screenshots don't show it: agents work from them. (Screen sharing in a browser is not tested.)
- With "Increase contrast" there is no light and no colour, only the last minute gets darker.
  With "Reduce motion" the light stays in its place and only grows.
- It is set anew twice a second and never animated; a whole screen in motion would keep the
  graphics chip busy.

✓ "is it getting dark?"
✗ a sun, hills, stars; red as an alarm; a light that pulses

## Lock screen

"Gute Nacht.", "Nachtruhe bis 06:00", "Deine Agents arbeiten weiter." in the middle of
the ring; the way out at the bottom, in one sentence. No clock, no button, no pointer.

- The time is the end of the **night**. If the screen is free earlier, for agents, the
  lock doesn't mention it: true, and nobody's invitation to come back.
- Every display shows it; the words to type appear on the first.

✓ "Zum vorzeitigen Entsperren einfach lostippen"
✗ "Bist du sicher?"; a countdown to the morning

## Typing

One word at a time in the middle, its typed letters `ink`, the rest `ink-muted`. The word
before is `ink-dim`, the next one `ink-muted`; the number stands below. A word is finished
with its last letter and the next one is there at once: no key between words, and a space or
Return from habit does nothing. A wrong key: the word goes grey and shakes once. No sound, no
red, nothing is lost. It is meant to be long, not hard: words are short, familiar and lower case.

**The door.** With the first letter the ring shrinks into the head of a person who holds a
door shut from the other side. The floor is the ring's line laid flat: `track`, and `ink` as
far as the words have got, 640 wide. The door stands where the light ends.

| Words typed | The person |
|---|---|
| to 8 % | leans on the door, a hand in the pocket |
| to 30 % | digs the heels in |
| to 62 % | turns round and pushes |
| to 93 % | puts the whole weight into it |
| the rest | runs out of floor, and with the last word falls |

A letter nudges the door, a word moves it and the person takes a step, a wrong key lets them
push it back a little; what is typed stays typed. The rules for the picture:

- Only here. The resting lock screen, pill, menu and Chrome have no figures.
- It always shows how far you are, and it says nothing: no face, no text, no sound.
- Same line as the ring, same two colours, outlined (`stroke-figure`).
- It moves only after a key and then stands still. The lock is up for hours.
- VoiceOver doesn't mention it; it reads the word and the count.

✗ a second character, a name, a reaction to how fast someone types

## Motion

Things fade; only the ring, a wrong word and the person at the door move. Times are tokens.

| | |
|---|---|
| pill arrives, the ring becomes the head when typing starts | 400 ms |
| pill leaves, texts come and go | 200 ms |
| wrong key | 300 ms, 8 to each side |
| the door after a key | 360 ms, slowing down |
| the fall after the last word | 900 ms; the lock doesn't wait for it |
| the dusk before the lock | 5 min, the last one fastest |
| the lock closes: from the dusk to black, then the words | 1.5 s |
| the lock opens in the morning | 1 s |

- From the first moment of the dusk the screen only gets darker, until it is black.
- Keys and clicks belong to the lock from its first moment, whatever is still fading.
- With "Reduce motion" nothing glides, swings or falls; fading stays. The door then stands in
  its new place with every word.

✗ anything that loops, bounces or pulses

## Icon

A gate standing in the low sun: Momban is the gatekeeper, and the day is ending. One shape,
three drawings, all made by [`design/icon/draw.py`](../design/icon/draw.py):

| Drawing | Where |
|---|---|
| `app.svg` | the app from 128 pixels up, Chrome at 128 |
| `small.svg`, bigger sun, wider gate | the app at 64 pixels, Chrome at 16, 32 and 48 |
| `Resources/MenuBar.svg`, one colour | the menu bar, 16 points |

The menu bar's mark never changes; the time beside it does. Rules for use:
[`design/icon/README.md`](../design/icon/README.md).

✗ a badge, a state or a movement in the mark; the icon inside pill, menu or lock screen

## Voice

As for a thousand strangers: calm, general, short. A sentence says what applies or what
happens next. No exclamation marks, emoji, questions, "leider", "bitte" or "du musst".
A button is named for what it does.

| Word | Means |
|---|---|
| Nachtruhe | the time from start to end |
| gesperrt, Sperre | the black screen |
| vorzeitig entsperren | typing the words |
| verschärfen, lockern | stricter, at once; looser, after 24 hours |

| ✓ | ✗ |
|---|---|
| Für heute aufgebraucht | Limit erreicht!! |
| Gilt ab Di. 14:01 | Änderung erfolgreich gespeichert |
| Gleich ist Schluss | Leg endlich das Handy weg |

## Accessibility

- VoiceOver reads the pill, the dial and the word to type as one sentence each, with
  durations spoken in full ("28 Minuten"). New states are announced.
- The lock needs only the keyboard, the menu and the pill take Tab when keyboard navigation
  is on in macOS. Focus is macOS's own ring in the app, a 2-point `ink` ring in Chrome.
- Buttons are 36 high, 28 in the pill.

## Chrome

Whatever Momban puts into a web page is a piece of Momban: black, Host Grotesk, the
same words, also on a white page. It never imitates the page and never borrows its
colours, except for a line that has to disappear in YouTube's own.

- During the night LinkedIn's feed and YouTube show the lock screen's sister: ring,
  "Nachtruhe.", until when.
- The font comes out of the extension's own script (`src/font.js`), not as a file of the
  extension: a page could find such a file and tell that Momban is installed.

✓ a black pill next to the YouTube logo
✗ a card with LinkedIn's blue

## Trying something out

```sh
scripts/tokens.py                  # after a change to tokens.json
scripts/tokens.py --check          # contrast, stray colours, is Tokens.swift current
scripts/screens.py OUT             # every state of the real app, on a hidden display
python3 docs/guide/build.py        # the guide with pictures
```

Look at every picture in real size and small before you show it to anyone.
