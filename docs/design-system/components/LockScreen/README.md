# LockScreen

Full screen, `ground`, nothing but words and the ring. Two states.

**Locked:** „Gute Nacht.“ (`display`), „Gesperrt bis 06:00“ (`title`, `ink-muted`), and a hint in `caption` `ink-dim`: „Zum vorzeitigen Entsperren einfach lostippen“. There is no button: typing is the way out.

**Typing:** one word at a time in `word` size, the previous and next word in `ink-dim` beside it, the counter „137 von 400 Wörtern“ below, and the ring filling with progress. A mistyped letter turns the word `ink-muted` and shakes it once, without sound or red.

Unlocking early buys 30 minutes. In strict mode the hint reads „Strikt bis 06:00“ and typing does nothing.
