#!/usr/bin/env python3
"""Four shapes for the notice that used to be a pill, one board each, plus all four on one page.

    design/notice/draw.py OUT      # OUT/Mitteilung-*.dc.html for the design canvas, OUT/*.html to look at
"""
import importlib.util, pathlib, sys

sys.dont_write_bytecode = True
HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('style', HERE.parent / 'style/draw.py')
s = importlib.util.module_from_spec(spec); spec.loader.exec_module(s)
t, rect, ring, fade, uid = s.t, s.rect, s.ring, s.fade, s.uid

INK, MUTED, LINE, HAIR = '#ededed', '#8a8a8a', '#3a3a3a', '#262626'
W, H = 480, 268
SOON, LAST = ('Nachtruhe in 29 min', 'Zeit, langsam abzuschließen', .04, False), ('Nachtruhe in 3 min 17 s', 'Einmal pro Abend verlängerbar', .89, True)


def cross(x, y): return f'<path d="M{x - 4} {y - 4}l8 8M{x + 4} {y - 4}l-8 8" stroke="{MUTED}" stroke-width="1.500" stroke-linecap="round"/>'
def box(x, y, w, h, r): return rect(x + .5, y + .5, w - 1, h - 1, '#000', r, f'stroke="{HAIR}"')
def text(x, y, a, b): return t(x, y, a, 15, INK) + t(x, y + 19, b, 13, MUTED)
def button(x, y, w, h, r): return rect(x + .5, y + .5, w - 1, h - 1, 'none', r, f'stroke="{LINE}"') + t(x + w / 2, y + h / 2 + 4.5, '+5 Minuten', 13, INK, 400, 'middle')


def notification(y, a, b, part, more):  # built
    w = 434 if more else 340; x = W - 16 - w
    return box(x, y, w, 64, 16) + ring(x + 32, y + 32, 14.5, part) + text(x + 60, y + 28, a, b) + (button(x + 290, y + 18, 98, 28, 8) if more else '') + cross(x + w - 26, y + 32)


def foot(y, a, b, part, more):  # the button below, full width
    w, h = 340, 112 if more else 64; x = W - 16 - w
    return box(x, y, w, h, 16) + ring(x + 32, y + 32, 14.5, part) + text(x + 60, y + 28, a, b) + (button(x + 12, y + 68, w - 24, 32, 8) if more else '') + cross(x + w - 26, y + 32)


def edge(y, a, b, part, more):  # hard corners, grows out of the screen's edge
    w = 434 if more else 340; x = W - w
    return box(x, y, w + 12, 64, 2) + ring(x + 32, y + 32, 14.5, part) + text(x + 60, y + 28, a, b) + (button(x + 290, y + 18, 98, 28, 2) if more else '') + cross(x + w - 26, y + 32)


def bar(y, a, b, part, more):  # no ring: the line lies along the bottom
    w = 390 if more else 300; x = W - 16 - w; c, g = uid(), uid()
    return (box(x, y, w, 64, 10) + f'<defs><clipPath id="{c}">{rect(x, y, w, 64, "#fff", 10)}</clipPath><linearGradient id="{g}" gradientUnits="userSpaceOnUse" x1="{x}" x2="{x + w}" y1="0" y2="0"><stop stop-color="{s.GOLD}"/><stop offset="1" stop-color="{s.AMBER}"/></linearGradient></defs>'
            f'<g clip-path="url(#{c})">{rect(x, y + 61, w, 3, "#2b2b2b")}{rect(x, y + 61, round(w * part, 1), 3, f"url(#{g})")}</g>' + text(x + 18, y + 27, a, b) + (button(x + 246, y + 17, 98, 28, 6) if more else '') + cross(x + w - 26, y + 31))


BOARDS = [('Mitteilung-1-Wie-macOS', '1. Wie eine Mitteilung von macOS', 'Der Ring steht, wo sonst das Icon ist. Ecken 16, Knopf 8, passend zum Menü. So ist es jetzt gebaut.', True, notification),
          ('Mitteilung-2-Knopf-darunter', '2. Knopf darunter', 'Immer gleich breit. Der Knopf bekommt eine eigene Zeile, dafür wird sie am Ende höher.', False, foot),
          ('Mitteilung-3-Kante', '3. Kante', 'Harte Ecken, direkt am Bildschirmrand. Am kantigsten, wirkt aber weniger wie macOS.', False, edge),
          ('Mitteilung-4-Linie', '4. Linie statt Ring', 'Die Farbe läuft unten entlang. Am flachsten, dafür fehlt der Ring, den alles andere hat.', False, bar)]


def desk(draw):
    a = uid()
    o = f'<defs>{fade(a, 0, H, ("#8fa3b5", "#a9b3bd", "#c7b6b4"))}</defs>' + rect(0, 0, W, H, f'url(#{a})') + rect(0, 0, W, 28, '#fff', 0, 'opacity=".55"') + s.mark(W - 118, 6, 16, '#111') + t(W - 97, 19, '4 min', 13, '#111', 500) + t(W - 12, 19, '21:41', 13, '#111', 500, 'end')
    return f'<svg width="{W * 1.75:g}" height="{H * 1.75:g}" viewBox="0 0 {W} {H}" style="display:block;border-radius:16px" aria-hidden="true">{o}{draw(44, *SOON)}{draw(132, *LAST)}</svg>'


def board(title, line, best, draw):
    tag = '<span style="font-size:15px;font-weight:500;line-height:22px;padding:5px 14px;border-radius:8px;background:#2d1533;color:#fff">Empfehlung</span>' if best else ''
    return (f'<div style="width:920px;height:660px;box-sizing:border-box;padding:40px;overflow:hidden;background:#fbf6ef;color:#2d1533;font-family:\'Host Grotesk\',system-ui,sans-serif;display:flex;flex-direction:column;gap:20px">'
            f'<div style="height:92px"><div style="display:flex;justify-content:space-between;align-items:flex-start"><h1 style="margin:0;font-size:32px;line-height:40px;font-weight:500;letter-spacing:-0.02em">{title}</h1>{tag}</div><p style="margin:4px 0 0;font-size:17px;line-height:24px;color:#6a5666">{line}</p></div>{desk(draw)}</div>')


if __name__ == '__main__':
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    face = f'<!doctype html><meta charset="utf-8"><style>@font-face{{font-family:"Host Grotesk";src:url(data:font/woff2;base64,{s.FONT}) format("woff2");font-weight:300 800}}body{{margin:0}}</style>'
    all4 = ''
    for f, title, line, best, draw in BOARDS:
        b = board(title, line, best, draw); all4 += b
        (out / f'{f}.dc.html').write_text(f'''<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Host+Grotesk:wght@300;400;500&amp;display=swap" rel="stylesheet">
<style>
body{{margin:0}}
</style>
</helmet>
{b}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":920,"height":660}}}}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
''')
    (out / 'overview.html').write_text(face + f'<div style="display:grid;grid-template-columns:920px 920px;background:#fbf6ef">{all4}</div>')
