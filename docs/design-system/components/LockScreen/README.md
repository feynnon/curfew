# LockScreen

Every display goes black. Two states.

**Resting:** in the middle a ring of `ring-lock` (at most half the screen's height) that fills over the whole night, and inside it „Gute Nacht.“ (`display`), „Nachtruhe bis 06:00“ (`title`, `ink-muted`), „Deine Agents arbeiten weiter.“ (`body`, `ink-muted`). At the bottom, `space-12` from the edge, „Zum vorzeitigen Entsperren einfach lostippen“ (`caption`, `ink-muted`). No button, no clock, no pointer.

The time is the end of the night, not of the lock: if the screen is free earlier for agents, the lock doesn't say so. True, and no invitation.

**Typing:** the ring shrinks into the head of a person who holds a door shut from the other side. The floor (`door-floor`, `track`) lights up in `sun-low` with the words, the door (`door-height`, `sun-high`) stands where the light ends, `door-to-word` above the middle. The person leans, digs in, pushes, and runs out of floor with the last word. Moves only after a key (`motion-push`). One word at a time, without a key between words in `word`: typed letters `ink`, the rest `ink-muted`. The word before in `ink-dim`, the next in `ink-muted`, both `word-side`. Below „17 von 40 Wörtern“, at the bottom what it brings: „Danach 30 Minuten frei · Esc löscht das Wort“. A wrong key turns the word `ink-muted` and shakes it once, and the person pushes the door back a little.

It closes in `motion-night`, on top of the dusk, whose red strip goes out on the black, so it never gets brighter first, and opens in `motion-morning`.
