# Ring

curfew's one motif: a `stroke-track` circle in `track`, an arc of `stroke-arc` in `ink` with round ends (2.5px in the pill), from the top, clockwise.

- **Progress** (pill, lock screen, typing, Chrome): the arc is what is already over. No dot, no numbers on it.
- **Dial** (menu): 24 hours, the arc is the night, the dot is now. Angle of an hour t: t/24 × 360° from the top. Hour labels only at 00, 06, 12, 18.
- Sizes are tokens: `ring-pill`, `ring-typing`, `ring-menu`, `ring-lock`. One per screen, never inside another, never spinning.
