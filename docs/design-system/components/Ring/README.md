# Ring

Momban's one motif: a `stroke-track` circle in `track`, an arc of `stroke-arc` with round ends, from the top, clockwise. The arc is the one line with a colour: `sun-high` at the top of the ring, `sun-low` at its foot, however long it is.

- **Progress** (pill, lock screen, Chrome): the arc is what is already over. No dot, no numbers on it.
- **Dial** (menu): 24 hours, the arc is the night, the dot is now, in `sun-high`. Angle of an hour t: t/24 × 360° from the top. Hour labels only at 00, 06, 12, 18.
- Sizes are tokens: `ring-pill`, `ring-menu`, `ring-lock`. One per screen, never inside another, never spinning.
