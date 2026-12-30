// The four boards of the design canvas, page "Abenddämmerung". node design/dusk/boards.mjs OUT CANVAS.json
// Writes OUT/project/*.dc.html and OUT/project/canvas.json: the index it was given, plus these boards.
import fs from 'fs'
import { createRequire } from 'module'
const { scene } = createRequire(import.meta.url)('./scene.js')
const [, , out, index] = process.argv
const W = 3088, IN = 2960, H = 2836, ground = '#0d0d0d'
const B = [
  ['Dusk-1-Horizont', '1 · Horizont', true, 'Fünf Minuten vorher glimmt es unten am Rand rot, von oben kommt die Nacht. In der letzten Minute sinkt sie bis zum Horizont, zuletzt geht der rote Streifen aus.', 'horizont'],
  ['Dusk-2-Nur-die-Pille', '2 · Nur die Pille', false, 'Die Pille ist die Sonne: erst Ziegelrot, dann Weinrot, dann schwarz. Der Bildschirm wird erst in der letzten Minute dunkel, wie heute.', 'pille'],
  ['Dusk-3-Rotes-Licht', '3 · Rotes Licht', false, 'Ab zehn Minuten vorher legt sich ein gleichmäßiges Rot über alles und wird langsam dunkler.', 'rotlicht'],
  ['Dusk-4-Finsternis', '4 · Finsternis', false, 'In der Pille wird eine kleine Sonne verdeckt. In der letzten Minute zieht sich das Licht zu einem Kreis zusammen, und aus seinem Rand wird der Ring der Sperre.', 'finsternis'],
]
const M = [['30 Minuten vorher', 1740], ['5 Minuten vorher', 300], ['Die letzte Minute, noch 20 s', 20], ['Der Moment ins Schwarz', -.4]]
const picked = [['Bis 5 Minuten vorher: wie immer', 300], ['Noch 2 Minuten', 120], M[2], M[3]]
const at = (v, L, w, o) => `<div style="position:relative;width:${w}px;height:${w * .625}px;overflow:hidden"><div style="position:absolute;left:0;top:0;transform:scale(${(w / 1440).toFixed(5)});transform-origin:0 0">${scene(v, L, o)}</div></div>`
const cap = t => `<div style="font-size:32px;line-height:44px;margin-bottom:12px;color:#c8c8c8">${t}</div>`
const board = ([, name, pick, what, v]) => `<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>${name}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Host+Grotesk:wght@300;400;500&amp;display=swap" rel="stylesheet">
<style>
body{margin:0}
a{color:#EDEDED}a:hover{color:#EDEDED}
</style>
</helmet>
<div style="width:${W}px;height:${H}px;box-sizing:border-box;padding:64px;overflow:hidden;background:${ground};color:#ededed;font-family:'Host Grotesk',system-ui,sans-serif">
<div style="height:200px"><div style="display:flex;align-items:center;gap:32px"><h1 style="margin:0;font-size:72px;line-height:84px;font-weight:300;letter-spacing:-0.02em">${name}</h1>${pick ? '<span style="font-size:32px;line-height:44px;border:2px solid #8a8a8a;border-radius:99px;padding:4px 28px">Gewählt, ab 5 Minuten vorher</span>' : ''}</div><p style="margin:12px 0 0;font-size:36px;line-height:48px;color:#a8a8a8;white-space:nowrap">${what}</p></div>
<div style="display:grid;grid-template-columns:1440px 1440px;gap:40px 80px">
${(pick ? picked : M).map(([t, L]) => `<div>${cap(t)}${at(v, L, 1440)}</div>`).join('\n')}
</div>
<div style="margin-top:56px">${cap('Dasselbe, wenn Warm läuft (2300 K, seine späte Stufe)')}<div style="display:flex;gap:32px">${(pick ? picked : M).map(([, L]) => at(v, L, 716, { warm: true })).join('\n')}</div></div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":${W},"height":${H}}}'>
class Component extends DCLogic {
renderVals() { return {}; }
}
</script>
</body>
</html>
`
fs.mkdirSync(out + '/project', { recursive: true })
const c = JSON.parse(fs.readFileSync(index, 'utf8'))
if (!c.pages.some(p => p.id === 'dusk')) c.pages.unshift({ id: 'dusk', name: 'Abenddämmerung' })
B.forEach((b, i) => {
  const f = b[0] + '.dc.html'
  fs.writeFileSync(`${out}/project/${f}`, board(b))
  c.boards[f] = { x: i * (W + 80), y: 0, w: W, h: H, title: b[1] + (b[2] ? ' (gewählt)' : ''), page: 'dusk' }
  if (!c.order.includes(f)) c.order.push(f)
})
c.notes.duskt1 = { x: 0, y: -320, text: 'Die Zeit vor der Sperre: vier Wege in die Abenddämmerung (1 ist gewählt)', kind: 'title1', maxW: 9000, page: 'dusk' }
fs.writeFileSync(out + '/project/canvas.json', JSON.stringify(c))
