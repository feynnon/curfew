// The real app's light and pill (scripts/screens.py OUT dusk-1 dusk-20s) over a made-up desktop, for the guide.
// node design/dusk/pictures.mjs OUT [path of playwright]   -> OUT/<state>-desk.png
import fs from 'fs'
import { createRequire } from 'module'
const { under, frame, W, H } = createRequire(import.meta.url)('./scene.js')
const [, , out, pw] = process.argv
const { chromium } = await import(pw ?? new URL('../../extension/node_modules/playwright/index.mjs', import.meta.url).href)
const b = await chromium.launch({ channel: 'chrome' }).catch(() => chromium.launch())
const page = await b.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 4 / 3 })
const img = (f, style) => `<img src="data:image/png;base64,${fs.readFileSync(`${out}/${f}.png`).toString('base64')}" style="position:absolute;${style}">`
for (const f of fs.readdirSync(out)) {
  const name = f.match(/^(dusk-.+)-pill\.png$/)?.[1]; if (!name) continue
  await page.setContent(`<style>body{margin:0}</style><div style="${frame}">${under(name === 'dusk-1' ? 67 : name === 'dusk-3' ? 187 : 21)}${img(name, 'inset:0;width:100%;height:100%')}${img(name + '-pill', 'right:8px;top:36px')}</div>`)
  await page.waitForTimeout(200); await page.screenshot({ path: `${out}/${name}-desk.png` })
}
await b.close()
