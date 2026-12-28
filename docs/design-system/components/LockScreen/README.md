# LockScreen

Every display goes black. Two states.

**Resting:** in the middle a ring of `ring-lock` (at most half the screen's height) that fills over the whole night, and inside it „Gute Nacht.“ (`display`), „Nachtruhe bis 06:00“ (`title`, `ink-muted`), „Deine Agents arbeiten weiter.“ (`body`, `ink-muted`). At the bottom, `space-12` from the edge, „Zum vorzeitigen Entsperren einfach lostippen“ (`caption`, `ink-muted`). No button, no clock, no pointer.

The time is the end of the night, not of the lock: if the screen is free earlier for agents, the lock doesn't say so. True, and no invitation.

**Typing:** the ring moves up and becomes `ring-typing`, now counting words. One word at a time in `word`: typed letters `ink`, the rest `ink-muted`. The word before in `ink-dim`, the next in `ink-muted`, both `word-side`. Below „17 von 400 Wörtern“, at the bottom what it brings: „Danach 30 Minuten frei · Esc löscht das Wort“. A wrong key turns the word `ink-muted` and shakes it once.

It closes in `motion-night`, on top of the dimmed screen, so it never gets brighter first, and opens in `motion-morning`.
