// Is what lies under the dusk still readable? Lays each colour pair over the whole screen, measures every
// 8th pixel and prints the worst contrast:
// in the upper two thirds, where the work is, and at the very bottom. node design/dusk/check.mjs [path of playwright]
import { createRequire } from 'module'
const req = createRequire(import.meta.url), { scene } = req('./scene.js')
const { chromium } = await import(process.argv[2] ?? new URL('../../extension/node_modules/playwright/index.mjs', import.meta.url).href)
const pairs = { 'black on white': ['#1d1d1f', '#ffffff'], 'grey on white': ['#5f5f64', '#ffffff'], 'white on black': ['#e6e6e6', '#16181c'], 'grey on black': ['#9a9a9a', '#16181c'] }
const b = await chromium.launch({ channel: 'chrome' }).catch(() => chromium.launch())
const page = await b.newPage({ viewport: { width: 1440, height: 900 } }), reader = await b.newPage()
const pixels = async (v, L, fill, warm) => {
  await page.setContent('<style>body{margin:0}</style>' + scene(v, L, { fill, warm }))
  const png = (await page.screenshot()).toString('base64')
  return reader.evaluate(async src => {
    const i = new Image(); i.src = 'data:image/png;base64,' + src; await i.decode()
    const c = new OffscreenCanvas(180, 113), x = c.getContext('2d'); x.imageSmoothingEnabled = false; x.drawImage(i, 0, 0, 180, 113)
    return [...x.getImageData(0, 0, 180, 113).data]
  }, png)
}
const lin = c => (c /= 255) <= .04045 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4
const lum = (d, i) => .2126 * lin(d[i]) + .7152 * lin(d[i + 1]) + .0722 * lin(d[i + 2])
console.log('worst in the upper two thirds / anywhere:', Object.keys(pairs).join(' · '))
for (const warm of [false, true]) for (const v of ['horizont', 'pille', 'rotlicht', 'finsternis']) for (const L of [1740, 600, 300, 61, 30]) {
  const row = []
  for (const [a, z] of Object.values(pairs)) {
    const p = await pixels(v, L, a, warm), q = await pixels(v, L, z, warm), all = []
    for (let i = 0; i < p.length; i += 4) { const m = lum(p, i), n = lum(q, i); all.push((Math.max(m, n) + .05) / (Math.min(m, n) + .05)) }
    const min = l => l.reduce((x, y) => Math.min(x, y)).toFixed(1).padStart(4)
    row.push(min(all.slice(0, 180 * 75)) + ' / ' + min(all))
  }
  console.log(warm ? 'Warm 2300K' : 'no Warm   ', v.padEnd(11), String(L).padStart(5) + ' s ', row.join('   '))
}
await b.close()
