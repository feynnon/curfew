#!/usr/bin/env python3
"""Builds docs/guide/momban-design-guide.html, one file with everything in it, from
page.html, tokens.json, the font of the Chrome half and the pictures in docs/screens.

    python3 docs/guide/build.py
"""
import base64, json, pathlib, re, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from tokens import ratio as contrast  # noqa: E402

T = json.loads((ROOT / "docs/design-system/tokens.json").read_text())
value = lambda t, theme="eclipse": t["value"] if isinstance(t["value"], str) else t["value"][theme]
COLOURS = {t["name"]: t for t in T["color"]["tokens"]}
names = [t for g in ("spacing", "radius", "stroke", "size", "motion") for t in T[g]["tokens"]]
css = ":root { " + " ".join(f"--{t['name']}: {value(t)};" for t in [*COLOURS.values(), *names]) + " }"
css += "\n@media (prefers-contrast: more) { :root { " + " ".join(f"--{n}: {value(t, 'eclipse-contrast')};" for n, t in COLOURS.items()) + " } }"

font = re.search(r'atob\("([^"]+)"\)', (ROOT / "extension/src/font.js").read_text()).group(1)
svg = lambda d: f'<svg viewBox="0 0 16 16" aria-hidden="true"><path d="{d}"/></svg>'
de = lambda r: f"{r:.1f}".replace(".", ",") if r < 10 else f"{r:.0f}"

USE = {"ground": "jede Fläche", "ink": "was jetzt zählt: Überschrift, getippte Buchstaben, der eine gefüllte Knopf",
       "ink-muted": "alles andere, was man lesen soll, in jeder Größe", "ink-dim": "nicht zum Lesen: das schon getippte Wort, gesperrte Knöpfe",
       "sun-high": "nur die Linie des Rings: oben, der Punkt für jetzt, die Tür", "sun-low": "nur die Linie des Rings: unten, und wo sie flach liegt",
       "line": "Rand eines Knopfs", "hairline": "Umriss von Mitteilung und Menü, Linie zwischen Zeilen", "track": "der leere Teil des Rings", "press": "unter dem Zeiger"}
colours = '<tr><th>Name</th><th class="hex">Wert</th><th>wofür</th><th>Kontrast</th></tr>'
for n, use in USE.items():
    v, more = value(COLOURS[n]), value(COLOURS[n], "eclipse-contrast")
    ratio = f"{de(contrast(v, '#000000'))} · {de(contrast(more, '#000000'))}" if n.startswith(("ink", "sun")) else ""
    colours += f'<tr><td><span class="sw" style="--c:{v}"></span><code>{n}</code></td><td class="n hex"><code>{v}</code></td><td>{use}</td><td class="n">{ratio}</td></tr>'

SAMPLE = {"word": "abendlicht", "display": "Gute Nacht.", "time": "06:00", "word-side": "wiese", "title": "Nachtruhe bis 06:00", "body": "Nachtruhe in 28 min", "caption": "Zum vorzeitigen Entsperren einfach lostippen", "label": "00 &nbsp; 06 &nbsp; 12 &nbsp; 18"}
FOR = {"word": "das Wort zum Tippen", "display": "eine Überschrift pro Bildschirm", "time": "die Zahl im Menü", "word-side": "die Wörter daneben", "title": "die Zeile darunter", "body": "Zeilen, Knöpfe, Mitteilung", "caption": "Hinweise; kleiner wird kein Satz", "label": "nur die Stunden am Zifferblatt"}
kinds = '<tr><th>Größe</th><th>Beispiel</th><th class="hex">wofür</th></tr>'
for s in sorted(T["type"]["groups"][0]["styles"], key=lambda s: -float(s["fontSize"][:-2])):
    n = s["name"]
    look = f"font-size:min({s['fontSize']},11vw);line-height:1.15;font-weight:{s['fontWeight']};letter-spacing:{s.get('letterSpacing', '0')};color:var(--ink)"
    kinds += f'<tr><td><code>{n}</code> {s["fontSize"][:-2]}</td><td style="{look}">{SAMPLE[n]}</td><td class="hex">{FOR[n]}</td></tr>'


def ring(size, part):
    size = int(size); r, c = size / 2 - 1.5, size / 2
    return (f'<svg class="ring" width="{size}" height="{size}" viewBox="0 0 {size} {size}" aria-hidden="true"><circle class="t" cx="{c}" cy="{c}" r="{r}"/>'
            f'<circle class="a" cx="{c}" cy="{c}" r="{r}" pathLength="100" stroke-dasharray="{part} 200" transform="rotate(-90 {c} {c})"/></svg>')


def dial(size=200):
    """The menu's dial: the night from 21:45 to 06:00, now is 14:03."""
    import math
    r, c = size / 2 - 1.5, size / 2
    at = lambda h, rr: (c + rr * math.sin(h / 24 * math.tau), c - rr * math.cos(h / 24 * math.tau))
    x, y = at(14.05, r)
    hours = "".join(f'<text x="{at(h, r - 16)[0]:.1f}" y="{at(h, r - 16)[1] + 4:.1f}" text-anchor="middle" fill="var(--ink-muted)" font-size="11" font-weight="500" letter-spacing=".06em">{h:02d}</text>' for h in (0, 6, 12, 18))
    return (f'<svg class="ring" width="{size}" height="{size}" viewBox="0 0 {size} {size}" aria-hidden="true"><circle class="t" cx="{c}" cy="{c}" r="{r}"/>'
            f'<circle class="a" cx="{c}" cy="{c}" r="{r}" pathLength="96" stroke-dasharray="33 200" style="stroke:url(#sun-dial)" transform="rotate({21.75 / 24 * 360 - 90} {c} {c})"/><circle class="dot" cx="{x:.1f}" cy="{y:.1f}" r="5"/>{hours}</svg>')


FILL = {"FONT": "data:font/woff2;base64," + font, "TOKENS": css, "COLOURS": colours, "TYPE": kinds, "DIAL": dial(),
        "YES": svg("M3 8.500l3.200 3.200L13 4.500"), "NO": svg("M4 4l8 8M12 4l-8 8"),
        "SPACE": "".join(f'<div><i style="width:{t["value"]}"></i><span class="cap">{t["value"][:-2]}</span></div>' for t in T["spacing"]["tokens"])}


def fill(m):
    what, *rest = m.group(1).split()
    if what in FILL: return FILL[what]
    if what == "IMG": return "data:image/webp;base64," + base64.b64encode((ROOT / f"docs/screens/{rest[0]}.webp").read_bytes()).decode()
    if what == "RING": return ring(*rest)
    raise KeyError(m.group(1))


html = re.sub(r"\{\{([^{}]+)\}\}", fill, (HERE / "page.html").read_text())
out = HERE / "momban-design-guide.html"
out.write_text(html)
print(out, len(html) // 1024, "KB")
