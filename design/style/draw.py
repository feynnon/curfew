#!/usr/bin/env python3
"""Four looks for the whole app that go with the icon, one board each.

    design/style/draw.py OUT      # OUT/Stil-*.dc.html for the design canvas, OUT/*.html to look at
"""
import math, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
FONT = re.search(r'atob\("([^"]+)"\)', (ROOT / 'extension/src/font.js').read_text()).group(1)
SKY = ('#221640', '#5b2a73', '#c4476f', '#f0805a')
GOLD, AMBER, CREAM, PLUM = '#ffd97f', '#ff8f45', '#fff1dc', '#221640'
F = "font-family=\"'Host Grotesk',system-ui,sans-serif\""


def t(x, y, s, size=15, fill=CREAM, w=400, a='start', ls=0):
    return f'<text x="{x}" y="{y}" {F} font-size="{size}" font-weight="{w}" fill="{fill}" text-anchor="{a}" letter-spacing="{ls}">{s}</text>'


def rect(x, y, w, h, fill, r=0, extra=''):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" {extra}/>'


def dot(x, y, r, fill, extra=''):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {extra}/>'


def arch(x, y, w, h, foot=0):
    """A gate: round on top, straight below, `foot` rounds the lower corners."""
    r = w / 2
    return (f'M{x} {y + h - foot}V{y + r}A{r} {r} 0 0 1 {x + w} {y + r}V{y + h - foot}'
            + (f'A{foot} {foot} 0 0 1 {x + w - foot} {y + h}H{x + foot}A{foot} {foot} 0 0 1 {x} {y + h - foot}Z' if foot else f'V{y + h}H{x}Z'))


def fade(i, y0, y1, cols):
    return (f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="0" y1="{y0}" x2="0" y2="{y1}">'
            + ''.join(f'<stop offset="{k / (len(cols) - 1):.3f}" stop-color="{c}"/>' for k, c in enumerate(cols)) + '</linearGradient>')


def svg(w, h, inner):
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block;border-radius:16px" aria-hidden="true">{inner}</svg>'


n = 0
def uid():
    global n; n += 1; return f'g{n}'


def gate(x, y, w, h, level, cols=SKY, foot=0, sun=None, dim=1.0, r=None):
    """The gate as a window: sky, and a sun whose middle stands `level` (0 to 1) up the opening."""
    c, s, k = uid(), uid(), uid()
    r = r or w * 0.3
    cy = y + h + r - level * (h - w * 0.5 + 2 * r)
    return (f'<defs><clipPath id="{c}"><path d="{arch(x, y, w, h, foot)}"/></clipPath>{fade(s, y, y + h, cols)}{fade(k, cy - r, cy + r, sun or (GOLD, AMBER))}</defs>'
            f'<g clip-path="url(#{c})" opacity="{dim}">{rect(x, y, w, h, f"url(#{s})")}{dot(x + w / 2, round(cy, 1), r, f"url(#{k})")}</g>')


def ring(cx, cy, r, part, start=0, w=3, track='#2b2b2b', cols=(GOLD, AMBER), tw=1.5):
    i = uid(); at = lambda f: f'{cx + r * math.sin(f * math.tau):.2f} {cy - r * math.cos(f * math.tau):.2f}'
    return (f'<defs>{fade(i, cy - r, cy + r, cols)}</defs><circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{track}" stroke-width="{tw}"/>'
            f'<path d="M{at(start)}A{r} {r} 0 {int(part > .5)} 1 {at(start + part)}" fill="none" stroke="url(#{i})" stroke-width="{w}" stroke-linecap="round"/>')


def mark(x, y, s, fill):
    return f'<g transform="translate({x} {y}) scale({s / 16})"><path d="M5.500 14.430V8A2.500 2.500 0 0 1 10.500 8V14.430A6.900 6.900 0 1 0 5.500 14.430Z" fill="{fill}"/></g>'


def person(x, y, k, fill, line=None, bg=None):
    """Pose 'both hands on the door' of the app; as a silhouette, or outlined like today."""
    J = [36, 113, 44, 92, 76, 62, 26, 78, 6, 92, 28, 92, 6, 106, 66, 30, 92, 5, 80, 3, 104, 36, 130, 6, 119, 2]
    P = [(J[i], -J[i + 1]) for i in range(0, 26, 2)]
    hd, nk, hp, a1, a2, b1, b2, l1, l2, l3, m1, m2, m3 = P
    L = [[nk, b1, b2], [hp, m1, m2, m3], [hp, l1, l2, l3], [nk, hp], [nk, a1, a2]]
    W = [11, 13, 13, 20, 11]
    pl = lambda p: ' '.join(f'{a},{b}' for a, b in p)
    o = f'<g transform="translate({x} {y}) scale({k})" stroke-linecap="round" stroke-linejoin="round" fill="none">'
    for p, w in zip(L, W):
        if line: o += f'<polyline points="{pl(p)}" stroke="{fill}" stroke-width="{w + 4}"/><polyline points="{pl(p)}" stroke="{bg}" stroke-width="{w - .5}"/>'
        else: o += f'<polyline points="{pl(p)}" stroke="{fill}" stroke-width="{w}"/>'
    o += (f'<circle cx="{hd[0]}" cy="{hd[1]}" r="13" fill="{bg}" stroke="{fill}" stroke-width="2.300"/>' if line else dot(hd[0] - 1, hd[1] - 3, 13.500, line or 'HEAD'))
    return o + '</g>'


W3, H1, W2, H2 = 437, 620, 664, 415


def desk(evening, title, time):
    a, g = uid(), uid()
    cols = ('#8fa3b5', '#a9b3bd', '#c7b6b4') if evening else ('#7fa9d6', '#a9c6e2', '#dfe6ea')
    o = f'<defs>{fade(a, 0, H1, cols)}<radialGradient id="{g}" cx=".5" cy="1" r=".75"><stop offset="0" stop-color="#d8412f" stop-opacity=".75"/><stop offset="1" stop-color="#d8412f" stop-opacity="0"/></radialGradient></defs>{rect(0, 0, W3, H1, f"url(#{a})")}'
    o += rect(-60, 190 if evening else 120, 330, 330, '#fff', 12) + ''.join(rect(-60, (232 if evening else 160) + 24 * i, w, 9, '#dcdfe4', 4) for i, w in enumerate((250, 290, 270, 285, 180, 0, 280, 262, 290, 150)))
    if evening: o += rect(0, 0, W3, H1, '#160b1c', 0, 'opacity=".12"') + rect(0, 0, W3, H1, f'url(#{g})')
    o += rect(0, 0, W3, 28, '#fff', 0, 'opacity=".55"') + mark(W3 - (118 if title else 72), 6, 16, '#111')
    if title: o += t(W3 - 97, 19, title, 13, '#111', 500)
    return o + t(W3 - 12, 19, time, 13, '#111', 500, 'end')


def pill(bg, icon, ink, mute, btn, btnink, x=W3 - 412, stroke='none', btnline='none'):
    return (rect(x, 42, 402, 62, bg, 31, f'stroke="{stroke}"') + icon + t(x + 58, 70, 'Nachtruhe in 3 min 17 s', 15, ink, 500) + t(x + 58, 89, 'Einmal pro Abend verlängerbar', 13, mute)
            + rect(x + 266, 58, 92, 30, btn, 15, f'stroke="{btnline}"') + t(x + 312, 78, '+5 Minuten', 13, btnink, 500, 'middle')
            + f'<path d="M{x + 374} 69l8 8M{x + 382} 69l-8 8" stroke="{mute}" stroke-width="1.500" stroke-linecap="round"/>')


def rows(x, y, w, ink, mute, step=30):
    return ''.join(t(x, y + i * step, a, 15, ink) + t(x + w, y + i * step, b, 15, mute, 400, 'end') for i, (a, b) in enumerate((('Nachtruhe', '21:45–06:00'), ('Entsperren', '400 Wörter'), ('Erinnerung', '30 min vorher'))))


def span(x, y, parts, ink, mute, big, small, a='middle'):
    s = ''.join(f'<tspan font-size="{big if i % 2 == 0 else small}" fill="{ink if i % 2 == 0 else mute}"{f' dx="{big // 5}"' if i == 2 else ' dx="3"' if i == 1 and len(parts) > 2 else ''}>{p.strip() if i == 1 and len(parts) > 2 else p}</tspan>' for i, p in enumerate(parts))
    return f'<text x="{x}" y="{y}" {F} font-weight="300" text-anchor="{a}" letter-spacing="-.5" xml:space="preserve">{s}</text>'


def button(x, y, w, fill, ink, s='Jetzt sperren', line='none'):
    return rect(x, y, w, 40, fill, 20, f'stroke="{line}"') + t(x + w / 2, y + 25, s, 15, ink, 500, 'middle')


def chrome(inner):
    return rect(0, 0, W3, H1, '#f1efec') + rect(0, 0, W3, 48, '#fff') + rect(16, 9, W3 - 76, 30, '#eceef1', 15) + t(32, 29, 'linkedin.com/feed', 13, '#444') + f'<image href="ICON" x="{W3 - 42}" y="14" width="20" height="20"/>' + inner


def words(cx, y, ink, mute, dim, size=62, side=22):
    return (f'<text x="{cx}" y="{y}" {F} font-size="{size}" font-weight="300" text-anchor="middle" letter-spacing="-1.500"><tspan fill="{ink}">schn</tspan><tspan fill="{mute}">ee</tspan></text>'
            + t(cx - 118, y, 'wiese', side, dim, 300, 'end') + t(cx + 118, y, 'lang', side, mute, 300) + t(cx, y + 44, '172 von 400 Wörtern', 13, mute, 400, 'middle'))


HINT = 'Zum vorzeitigen Entsperren einfach lostippen'
C = W2 / 2


# 1 The gate ---------------------------------------------------------------------------------
def tor():
    G, S, M = '#170d26', '#0c0615', '#b7a3bd'
    x = W3 - 412
    p = desk(1, '4 min', '21:41') + pill(G, gate(x + 18, 56, 28, 34, .3, r=9), CREAM, M, GOLD, PLUM)
    mx = W3 - 330
    m = desk(0, '', '14:03') + f'<path d="{arch(mx, 40, 320, 566, 26)}" fill="{G}"/>' + gate(mx + 12, 52, 296, 232, .86, r=52)
    m += span(mx + 160, 340, ('7', 'h', '42', ' min'), CREAM, M, 46, 18) + t(mx + 160, 366, 'bis zur Nachtruhe', 14, M, 400, 'middle') + rows(mx + 26, 410, 268, CREAM, M) + button(mx + 26, 496, 268, GOLD, PLUM) + t(mx + 160, 570, 'Einstellen mit momban set oder per Agent', 13, M, 400, 'middle')
    cx = W3 - 336
    c = chrome(rect(cx, 56, 320, 530, G, 14) + t(cx + 24, 92, 'Verbunden mit Momban', 14, M) + t(cx + 24, 112, 'Nachtruhe 21:45–06:00', 14, M) + gate(cx + 90, 138, 140, 168, .62, r=40)
               + span(cx + 160, 362, ('13', ' min'), CREAM, M, 42, 18) + t(cx + 160, 386, 'LinkedIn-Feed heute, 11 Beiträge übrig', 14, M, 400, 'middle') + button(cx + 24, 412, 272, 'none', CREAM, 'Feed jetzt sperren', '#5b4468')
               + rect(cx + 24, 476, 272, 1, '#3a2a48') + t(cx + 24, 508, 'YouTube heute', 15) + t(cx + 296, 508, '42 min', 15, M, 400, 'end') + t(cx + 24, 552, 'Tagesbudget ändern', 14, M))
    def lock(level, cols):
        return rect(0, 0, W2, H2, S) + gate(C - 62, 58, 124, 150, level, cols, r=36, sun=('#e59a4e', '#c4553f')) + t(C, 268, 'Gute Nacht.', 42, CREAM, 300, 'middle', -.8) + t(C, 298, 'Nachtruhe bis 06:00', 16, M, 400, 'middle') + t(C, 322, 'Deine Agents arbeiten weiter.', 13, M, 400, 'middle') + t(C, 392, HINT, 12, M, 400, 'middle')
    k = uid(); fx = 176
    ty = rect(0, 0, W2, H2, S) + f'<defs><linearGradient id="{k}" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="{SKY[1]}" stop-opacity="0"/><stop offset=".55" stop-color="{SKY[2]}"/><stop offset="1" stop-color="{SKY[3]}"/></linearGradient></defs>' + rect(fx, 72, 134, 110, f'url(#{k})') + rect(fx, 182, 312, 3, '#33213f', 1.5) + rect(fx, 182, 134, 3, GOLD, 1.5) + rect(fx + 134, 70, 5, 115, GOLD, 2.5) + person(fx + 142, 181, .86, CREAM).replace('HEAD', CREAM) + words(C, 276, CREAM, M, '#6d5a78') + t(C, 392, 'Danach 30 Minuten frei · Esc löscht das Wort', 12, M, 400, 'middle')
    kit = [('Eine Form', gate(0, 0, 74, 92, .82, r=22) + gate(94, 0, 74, 92, .5, r=22) + gate(188, 0, 74, 92, .14, r=22)), ('Grund, Text, Knopf', (G, S, CREAM, M, GOLD))]
    return (p, m, c, lock(.07, ('#0f0820', '#22123a', '#4a1f4a')), lock(.52, ('#170d30', '#3f1f58', '#963a63')), ty, kit)


# 2 The sun ----------------------------------------------------------------------------------
def sonne():
    G, S, M = '#1c1030', '#0b0613', '#b7a3c4'
    def disc(cx, cy, r, part, hi=(GOLD, AMBER), lo='#4a2750', edge=None):
        c, g = uid(), uid(); y = cy + r - 2 * r * part
        return f'<defs><clipPath id="{c}">{dot(cx, cy, r, "#fff")}</clipPath>{fade(g, cy - r, cy + r, hi)}</defs><g clip-path="url(#{c})">{rect(cx - r, cy - r, 2 * r, 2 * r, lo)}{rect(cx - r, y, 2 * r, 2 * r, f"url(#{g})")}{rect(cx - r, y - 1, 2 * r, 2, edge) if edge else ""}</g>'
    x = W3 - 412
    p = desk(1, '4 min', '21:41') + pill(G, disc(x + 32, 73, 15, .16), CREAM, M, 'none', CREAM, btnline='#6b5080')
    mx = W3 - 330
    m = desk(0, '', '14:03') + rect(mx, 40, 320, 560, G, 28) + disc(mx + 160, 182, 118, 1) + span(mx + 160, 190, ('7', 'h', '42', ' min'), PLUM, PLUM, 46, 17) + t(mx + 160, 216, 'bis zur Nachtruhe', 14, PLUM, 500, 'middle')
    m += rows(mx + 26, 354, 268, CREAM, M) + rect(mx + 26, 380 + 60, 0, 0, G) + button(mx + 26, 462, 268, CREAM, PLUM) + t(mx + 160, 556, 'Einstellen mit momban set oder per Agent', 13, M, 400, 'middle')
    cx = W3 - 336
    c = chrome(rect(cx, 56, 320, 530, G, 14) + t(cx + 24, 92, 'Verbunden mit Momban', 14, M) + t(cx + 24, 112, 'Nachtruhe 21:45–06:00', 14, M) + disc(cx + 160, 244, 104, .64, lo='#c9713f')
               + span(cx + 160, 256, ('13', ' min'), PLUM, PLUM, 46, 18) + t(cx + 160, 282, '11 Beiträge übrig', 14, PLUM, 500, 'middle') + t(cx + 160, 376, 'LinkedIn-Feed heute', 14, M, 400, 'middle') + button(cx + 24, 398, 272, 'none', CREAM, 'Feed jetzt sperren', '#6b5080')
               + rect(cx + 24, 462, 272, 1, '#3d2a52') + t(cx + 24, 496, 'YouTube heute', 15) + t(cx + 296, 496, '42 min', 15, M, 400, 'end') + t(cx + 24, 544, 'Tagesbudget ändern', 14, M))
    def lock(part):
        return rect(0, 0, W2, H2, S) + disc(C, 194, 142, part, ('#5a2350', '#3a1636'), '#1a0f28', AMBER) + t(C, 192, 'Gute Nacht.', 42, CREAM, 300, 'middle', -.8) + t(C, 222, 'Nachtruhe bis 06:00', 16, '#cdbbd3', 400, 'middle') + t(C, 246, 'Deine Agents arbeiten weiter.', 13, '#cdbbd3', 400, 'middle') + t(C, 392, HINT, 12, M, 400, 'middle')
    fx = 176
    ty = rect(0, 0, W2, H2, S) + rect(fx, 182, 312, 3, '#33213f', 1.5) + rect(fx, 182, 134, 3, AMBER, 1.5) + rect(fx + 134, 70, 5, 115, CREAM, 2.5) + person(fx + 142, 181, .86, '#c4476f').replace('HEAD', GOLD) + words(C, 276, CREAM, M, '#6d5a78') + t(C, 392, 'Danach 30 Minuten frei · Esc löscht das Wort', 12, M, 400, 'middle')
    kit = [('Eine Form', disc(46, 46, 46, 1) + disc(156, 46, 46, .5) + disc(266, 46, 46, .16)), ('Grund, Text, Knopf', (G, S, CREAM, M, AMBER))]
    return (p, m, c, lock(.05), lock(.636), ty, kit)


# 3 One line in colour -----------------------------------------------------------------------
def linie():
    G, M, I = '#000000', '#8a8a8a', '#ededed'
    x = W3 - 412
    p = desk(1, '4 min', '21:41') + pill(G, ring(x + 32, 73, 11, .88, w=2.5), I, M, 'none', I, btnline='#3a3a3a')
    mx = W3 - 330
    a = lambda h: ((mx + 160 + 116 * math.sin(h / 24 * math.tau)), 182 - 116 * math.cos(h / 24 * math.tau))
    m = desk(0, '', '14:03') + rect(mx, 40, 320, 520, G, 22) + ring(mx + 160, 182, 116, 8.25 / 24, 21.75 / 24) + dot(round(a(14.05)[0], 1), round(a(14.05)[1], 1), 5, GOLD)
    m += ''.join(t(mx + 160 + 98 * math.sin(h / 24 * math.tau), 186 - 98 * math.cos(h / 24 * math.tau), f'{h:02d}', 11, M, 500, 'middle') for h in (0, 6, 12, 18))
    m += span(mx + 160, 186, ('7', 'h', '42', ' min'), I, M, 40, 15) + t(mx + 160, 212, 'bis zur Nachtruhe', 13, M, 400, 'middle') + rows(mx + 24, 346, 272, I, M) + button(mx + 24, 434, 272, I, '#000') + t(mx + 160, 520, 'Einstellen mit momban set oder per Agent', 13, M, 400, 'middle')
    cx = W3 - 336
    c = chrome(rect(cx, 56, 320, 530, G, 14) + t(cx + 24, 92, 'Verbunden mit Momban', 14, M) + t(cx + 24, 112, 'Nachtruhe 21:45–06:00', 14, M) + ring(cx + 160, 254, 114, .36) + t(cx + 160, 226, 'LinkedIn-Feed heute', 13, M, 400, 'middle') + span(cx + 160, 270, ('13', ' min'), I, M, 40, 15) + t(cx + 160, 294, '11 Beiträge übrig', 13, M, 400, 'middle')
               + button(cx + 24, 394, 272, 'none', I, 'Feed jetzt sperren', '#3a3a3a') + rect(cx + 24, 458, 272, 1, '#262626') + t(cx + 24, 492, 'YouTube heute', 15, I) + t(cx + 296, 492, '42 min', 15, M, 400, 'end') + t(cx + 24, 548, 'Tagesbudget ändern', 14, M))
    def lock(part):
        return rect(0, 0, W2, H2, G) + ring(C, 194, 136, part) + t(C, 192, 'Gute Nacht.', 42, I, 300, 'middle', -.8) + t(C, 222, 'Nachtruhe bis 06:00', 16, M, 400, 'middle') + t(C, 246, 'Deine Agents arbeiten weiter.', 13, M, 400, 'middle') + t(C, 392, HINT, 12, M, 400, 'middle')
    fx = 176
    ty = rect(0, 0, W2, H2, G) + rect(fx, 182, 312, 1.5, '#2b2b2b') + rect(fx, 181.500, 134, 3, AMBER, 1.5) + rect(fx + 134, 70, 3, 114, GOLD, 1.5) + person(fx + 140, 181, .86, I, True, G) + words(C, 276, I, M, '#5a5a5a') + t(C, 392, 'Danach 30 Minuten frei · Esc löscht das Wort', 12, M, 400, 'middle')
    kit = [('Eine Form', rect(-12, -10, 340, 112, G, 14) + ring(46, 46, 42, .9) + ring(156, 46, 42, .5) + ring(266, 46, 42, .16)), ('Grund, Text, Knopf', (G, '#262626', I, M, AMBER))]
    return (p, m, c, lock(.05), lock(.636), ty, kit)


# 4 Poster -----------------------------------------------------------------------------------
def plakat():
    V, P, D, M = '#5b2a73', '#f0805a', '#1a0f30', '#b9a6c9'
    def hill(w, h, y, bend, fill): return f'<path d="M0 {y}Q{w / 2} {y - bend} {w} {y}V{h}H0Z" fill="{fill}"/>'
    x = W3 - 412
    p = desk(1, '4 min', '21:41') + pill('#ffc978', mark(x + 17, 57, 32, PLUM), PLUM, '#5a3340', PLUM, '#ffe7bd')
    mx = W3 - 330
    c1 = uid()
    m = desk(0, '', '14:03') + f'<defs><clipPath id="{c1}">{rect(mx, 40, 320, 560, "#fff", 28)}</clipPath></defs><g clip-path="url(#{c1})">{rect(mx, 40, 320, 560, P)}{dot(mx + 262, 120, 96, "#ffc978")}</g>'
    m += span(mx + 24, 268, ('7', 'h', '42', ' min'), PLUM, PLUM, 66, 22, 'start') + t(mx + 26, 300, 'bis zur Nachtruhe', 17, PLUM, 500) + rows(mx + 26, 366, 268, PLUM, PLUM) + button(mx + 26, 462, 268, PLUM, '#ffe7bd') + t(mx + 26, 560, 'Einstellen mit momban set oder per Agent', 13, PLUM, 500)
    cx = W3 - 336; c2 = uid()
    c = chrome(f'<defs><clipPath id="{c2}">{rect(cx, 56, 320, 530, "#fff", 14)}</clipPath></defs><g clip-path="url(#{c2})">{rect(cx, 56, 320, 530, V)}{dot(cx + 262, 132, 90, "#c4476f")}</g>' + t(cx + 24, 92, 'Verbunden mit Momban', 14, CREAM)
               + span(cx + 24, 268, ('13', ' min'), CREAM, CREAM, 66, 22, 'start') + t(cx + 26, 300, 'LinkedIn-Feed heute', 17, CREAM, 500) + t(cx + 26, 324, '11 Beiträge übrig', 15, '#e3cfe9') + button(cx + 24, 372, 272, '#ffc978', PLUM, 'Feed jetzt sperren') + t(cx + 24, 476, 'YouTube heute', 15) + t(cx + 296, 476, '42 min', 15, CREAM, 400, 'end') + t(cx + 24, 552, 'Tagesbudget ändern', 14, '#e3cfe9'))
    def lock(y, f1, f2):
        return rect(0, 0, W2, H2, '#0d0719') + hill(W2, H2, y + 34, 90, f1) + hill(W2, H2, y + 88, 90, f2) + t(40, 96, 'Gute Nacht.', 62, CREAM, 300, 'start', -1.4) + t(43, 132, 'Nachtruhe bis 06:00', 18, M) + t(43, 158, 'Deine Agents arbeiten weiter.', 14, M) + t(43, 384, HINT, 12, '#cdbcd8')
    fx = 176
    ty = rect(0, 0, W2, H2, D) + rect(0, 185, 134 + fx, H2 - 185, V) + rect(fx + 134, 185, W2, H2 - 185, '#2a1745') + rect(fx + 130, 62, 9, 123, '#ffc978') + person(fx + 143, 181, .9, P).replace('HEAD', '#ffc978') + words(C, 280, CREAM, '#c9b6d6', '#c9b6d6') + t(C, 392, 'Danach 30 Minuten frei · Esc löscht das Wort', 12, '#d6c6e0', 400, 'middle')
    kit = [('Eine Farbe je Fläche', ''.join(rect(i * 66, 0, 56, 92, f, 10) for i, f in enumerate(('#ffc978', P, '#c4476f', V, D)))), ('Grund, Text, Knopf', (D, P, CREAM, PLUM, '#ffc978'))]
    return (p, m, c, lock(330, '#1b1030', '#241440'), lock(230, '#24143c', '#43204f'), ty, kit)


BOARDS = [
    ('Stil-1-Das-Tor', 'Das Tor', 'Das Tor aus dem Logo wird zum Fenster. Darin sinkt am Tag die Sonne, und nachts geht sie wieder auf.',
     'Empfehlung: Form und Farben kommen direkt aus dem Logo. Der Sperrbildschirm bleibt fast schwarz.', tor),
    ('Stil-2-Die-Sonne', 'Die Sonne', 'Aus dem dünnen Ring wird eine volle Scheibe. Sie füllt und leert sich, die Zeit steht mitten darin.', '', sonne),
    ('Stil-3-Eine-Linie-Farbe', 'Eine Linie Farbe', 'Alles bleibt schwarz und dünn wie heute, nur der Ring trägt die Farben der Sonne. Die kleinste Änderung.', '', linie),
    ('Stil-4-Plakat', 'Plakat', 'Große Farbflächen, große Schrift, keine Verläufe. Jedes Fenster hat seine eigene Farbe aus dem Logo.', '', plakat)]


def cap(s): return f'<div style="font-size:15px;line-height:22px;color:#6a5666">{s}</div>'
def col(s, inner): return f'<div style="display:flex;flex-direction:column;gap:8px">{cap(s)}{inner}</div>'


def page(title, line, why, look):
    p, m, c, l1, l2, ty, kit = look()
    (k1, shapes), (k2, cols) = kit
    panel = rect(0, 0, W2, H2, '#f1e8dc') + t(36, 48, k1, 15, '#6a5666') + f'<g transform="translate(36 74)">{shapes}</g>' + t(36, 222, k2, 15, '#6a5666') + ''.join(dot(64 + i * 72, 272, 28, f, 'stroke="#d9cbbb"') for i, f in enumerate(cols)) + t(36, 366, 'Host Grotesk, wie bisher', 30, '#2d1533', 300, 'start', -.4)
    row = lambda g, *a: f'<div style="display:flex;gap:{g}px">' + ''.join(a) + '</div>'
    return (f'<div style="width:1440px;height:1860px;box-sizing:border-box;padding:48px;overflow:hidden;background:#fbf6ef;color:#2d1533;font-family:\'Host Grotesk\',system-ui,sans-serif;display:flex;flex-direction:column;gap:32px">'
            f'<div style="display:flex;justify-content:space-between;align-items:flex-start;height:124px"><div style="display:flex;flex-direction:column;gap:6px"><h1 style="margin:0;font-size:40px;line-height:48px;font-weight:500;letter-spacing:-0.02em">{title}</h1><p style="margin:0;font-size:20px;line-height:28px;color:#6a5666">{line}</p>'
            + (f'<p style="margin:0;font-size:20px;line-height:28px;font-weight:500;max-width:1180px">{why}</p></div><span style="font-size:15px;font-weight:500;line-height:22px;padding:5px 16px;border-radius:999px;background:#2d1533;color:#fff">Empfehlung</span></div>' if why else '</div></div>')
            + row(16.5, col('Pille, 21:41', svg(W3, H1, p)), col('Menü, 14:03', svg(W3, H1, m)), col('In Chrome', svg(W3, H1, c)))
            + row(16, col('Sperrbildschirm, 22:10', svg(W2, H2, l1)), col('Sperrbildschirm, 03:00', svg(W2, H2, l2)))
            + row(16, col('Beim Tippen', svg(W2, H2, ty)), col('Bausteine', svg(W2, H2, panel))) + '</div>')


if __name__ == '__main__':
    import base64
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    icon = 'data:image/png;base64,' + base64.b64encode((ROOT / 'extension/src/icons/48.png').read_bytes()).decode()
    for f, title, line, why, look in BOARDS:
        b = page(f'{f[5]}. {title}', line, why, look).replace('ICON', icon)
        (out / f'{f}.html').write_text(f'<!doctype html><meta charset="utf-8"><style>@font-face{{font-family:"Host Grotesk";src:url(data:font/woff2;base64,{FONT}) format("woff2");font-weight:300 800}}body{{margin:0}}</style>{b}')
        (out / f'{f}.dc.html').write_text(f'''<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>Stil: {title}</title>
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
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1440,"height":1860}}}}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
''')
