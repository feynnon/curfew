# Pill

Momban's only notification, built like one of macOS and a pill only by name: `radius-notice`, the ring where the icon would be. Its own window at the top right, above everything, without taking the focus. `pill-height`, at least `pill-width` wide, growing with its text: `ring-pill`, a line in `body`, a line in `caption` `ink-muted`, at most one small button, a × that hides it until the next reminder.

| When | Line 1 | Line 2 |
|---|---|---|
| 30, 10 min before | Nachtruhe in 28 min | Zeit, langsam abzuschließen |
| last 5 min | Nachtruhe in 3 min 17 s | Einmal pro Abend verlängerbar, with „+5 Minuten“ |
| last minute | Nachtruhe in 42 s | Gleich ist Schluss |
| after a login at night | Gesperrt wird in 1 min 35 s | Nachtruhe bis 06:00 |

It arrives from 8px above in `motion-arrive` and fades in `motion-quick`.
