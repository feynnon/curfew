#!/usr/bin/env python3
"""boards.py STILLS OUT : one canvas board per draft, its four states in real size, from stills.mjs."""
import pathlib, re, sys
src, out = map(pathlib.Path, sys.argv[1:3]); out.mkdir(parents=True, exist_ok=True)
BOARDS = {"side": ("Tuer-1-Dagegen", "1 · Er hält dagegen", True), "gap": ("Tuer-2-Tuerspalt", "2 · Türspalt", False),
          "above": ("Tuer-3-Drehtuer", "3 · Drehtür", False), "under": ("Tuer-4-Licht", "4 · Licht unter der Tür", False)}
STATES = [("start", "Start"), ("mitte", "Hälfte"), ("falsch", "Falscher Buchstabe"), ("ende", "Letztes Wort")]
W, H = 3088, 2176
for key, (name, title, pick) in BOARDS.items():
    cells = "".join(f'''<div style="display:flex;flex-direction:column;gap:16px"><p style="margin:0;font-size:28px;line-height:36px;color:#8A8A8A">{label}</p><svg width="1440" height="900" viewBox="0 0 1440 900" role="img" aria-label="{title}, {label}" style="display:block;background:#000">{(src / f"{key}-{state}.svg.txt").read_text()}</svg></div>''' for state, label in STATES)
    pill = '<p style="margin:0;padding:8px 24px;border:2px solid #EDEDED;border-radius:999px;font-size:28px;line-height:36px">Empfehlung</p>' if pick else ""
    (out / f"{name}.dc.html").write_text(f'''<!doctype html>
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
a{{color:#EDEDED}}a:hover{{color:#EDEDED}}
</style>
</helmet>
<div style="width:{W}px;height:{H}px;box-sizing:border-box;padding:64px;background:#141414;color:#EDEDED;font-family:'Host Grotesk',system-ui,sans-serif;display:flex;flex-direction:column;gap:32px"><div style="display:flex;align-items:center;gap:32px"><h1 style="margin:0;font-size:64px;line-height:68px;font-weight:300;letter-spacing:-.02em">{title}</h1>{pill}</div><div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:48px 80px">{cells}</div></div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{W},"height":{H}}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
''')
