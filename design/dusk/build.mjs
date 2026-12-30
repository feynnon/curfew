// film.html + scene.js + the font -> abenddaemmerung.html, one file for `share`. node design/dusk/build.mjs
import fs from 'fs'
const at = p => new URL(p, import.meta.url)
const font = fs.readFileSync(at('../../Resources/Fonts/HostGrotesk.ttf')).toString('base64')
// from check.mjs, 61 s before the lock, upper two thirds, without Warm
const rows = JSON.parse(fs.readFileSync(at('readable.json'))).map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('\n')
const put = { TABLE: rows, SCENE: fs.readFileSync(at('scene.js'), 'utf8'), FONT: font }
let page = fs.readFileSync(at('film.html'), 'utf8')
for (const [k, v] of Object.entries(put)) page = page.replace(new RegExp(`\\b${k}\\b`), () => v)
fs.writeFileSync(at('abenddaemmerung.html'), page)
