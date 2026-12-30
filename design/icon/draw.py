#!/usr/bin/env python3
"""Draws Momban's icon and writes every file made from it.

    design/icon/draw.py        # needs rsvg-convert (brew install librsvg) and macOS's iconutil

One shape, a gate standing in the low sun, in three drawings: `app` from 128 pixels up,
`small` below that (bigger sun, wider gate), `menubar` in one colour. The results are
committed, so scripts/build.sh only copies them.
"""
import math, pathlib, subprocess, tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SKY = ('#221640', '#5b2a73', '#c4476f', '#f0805a')
SUN = ('#ffd97f', '#ff8f45')
TILE = 412  # half the tile: 100 free of 1024 on each side, as macOS wants it


def tile(r=TILE, n=5, steps=200):
    """macOS's rounded square, a superellipse."""
    p = []
    for i in range(steps):
        a = 2 * math.pi * i / steps
        c, s = math.cos(a), math.sin(a)
        p.append(f'{512 + r * math.copysign(abs(c) ** (2 / n), c):.1f} '
                 f'{512 + r * math.copysign(abs(s) ** (2 / n), s):.1f}')
    return 'M' + 'L'.join(p) + 'Z'


def fade(name, top, foot, stops):
    return (f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="0" y1="{top}" x2="0" y2="{foot}">'
            + ''.join(f'<stop offset="{i / (len(stops) - 1):.3g}" stop-color="{c}"/>' for i, c in enumerate(stops))
            + '</linearGradient>')


def gate(c, r, a, fill):
    """The sun, radius r around c, with a gate 2a wide cut out of it down to the ground."""
    y = round(c + math.sqrt(r * r - a * a), 2)
    return f'<path d="M{c - a} {y}V{c}A{a} {a} 0 0 1 {c + a} {c}V{y}A{r} {r} 0 1 0 {c - a} {y}Z" fill="{fill}"/>'


def icon(r, a, box='0 0 1024 1024'):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}"><defs>'
            + fade('g', 140, 900, SKY) + fade('s', 512 - r, 512 + r, SUN)
            + f'</defs><path d="{tile()}" fill="url(#g)"/>{gate(512, r, a, "url(#s)")}</svg>\n')


BIG, SMALL = (264, 98), (306, 116)
MENUBAR = ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">'
           + gate(8, 6.9, 2.5, '#000') + '</svg>\n')


def png(svg, px, to):
    subprocess.run(['rsvg-convert', '-w', str(px), '-h', str(px), '-o', str(to)], input=svg.encode(), check=True)


if __name__ == '__main__':
    (HERE / 'app.svg').write_text(icon(*BIG))
    (HERE / 'small.svg').write_text(icon(*SMALL))
    (ROOT / 'Resources/MenuBar.svg').write_text(MENUBAR)
    # Only 64 to 512 pixels: with a smaller or larger picture inside, macOS 26 puts the icon on a grey plate.
    with tempfile.TemporaryDirectory() as t:
        s = pathlib.Path(t) / 'AppIcon.iconset'; s.mkdir()
        png(icon(*SMALL), 64, s / 'icon_32x32@2x.png')
        for px, names in {128: ['128x128'], 256: ['128x128@2x', '256x256'], 512: ['256x256@2x', '512x512']}.items():
            for n in names: png(icon(*BIG), px, s / f'icon_{n}.png')
        subprocess.run(['iconutil', '-c', 'icns', str(s), '-o', str(ROOT / 'Resources/AppIcon.icns')], check=True)
    # Chrome has no room to give away: the tile reaches the edge.
    for px in (16, 32, 48, 128):
        png(icon(*(SMALL if px < 128 else BIG), box='100 100 824 824'), px, ROOT / f'extension/src/icons/{px}.png')
