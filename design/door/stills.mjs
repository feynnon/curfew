// node design/door/stills.mjs OUT : every draft in its four states, 1440 × 900, as SVG and PNG.
import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), out = path.resolve(process.argv[2]); fs.mkdirSync(out, { recursive: true });
const { chromium } = createRequire(process.env.PLAYWRIGHT_FROM || here + '/')('playwright-core');
const font = fs.readFileSync(path.join(here, '../../docs/design-system/fonts/HostGrotesk.ttf')).toString('base64');
const b = await chromium.launch(), page = await b.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
await page.setContent(`<style>@font-face{font-family:'Host Grotesk';src:url(data:font/ttf;base64,${font});font-weight:300 800}body{margin:0;background:#000}svg{display:block}</style><p style="font:300 20px 'Host Grotesk'">x</p><div id=o></div>`);
await page.addScriptTag({ path: path.join(here, 'door.js') });
const T = 400;
const ST = {
  start:  { p: 0, kick: 0, back: 0, index: 0, total: T, prev: '', word: 'laterne', next: 'wolke', typed: 1 },
  mitte:  { p: 204 / T, kick: .6, back: 0, index: 204, total: T, prev: 'klar', word: 'dach', next: 'funke', typed: 3 },
  falsch: { p: 204 / T, kick: 0, back: 1, index: 204, total: T, prev: 'klar', word: 'dach', next: 'funke', typed: 2, wrong: true, shake: 8 },
  ende:   { p: 399 / T, kick: 0, back: 0, index: 399, total: T, prev: 'wiese', word: 'morgen', next: '', typed: 4 },
};
for (const v of ['side', 'gap', 'above', 'under']) for (const [n, s] of Object.entries(ST)) {
  const svg = await page.evaluate(async ([v, s]) => {
    await document.fonts.load("300 104px 'Host Grotesk'"); await document.fonts.load("400 13px 'Host Grotesk'"); document.querySelector('p')?.remove();
    const m = document.createElement('canvas').getContext('2d'); m.font = "300 104px 'Host Grotesk'"; m.letterSpacing = '-3.12px';
    s.width = m.measureText(s.word).width;
    const x = Door.scenes[v](s) + Door.words(s);
    document.getElementById('o').innerHTML = `<svg width="1440" height="900" viewBox="0 0 1440 900">${x}</svg>`;
    return x;
  }, [v, s]);
  fs.writeFileSync(path.join(out, `${v}-${n}.svg.txt`), svg.replaceAll('g2l', `${n}-l`).replaceAll('g2', `${n}-d`)); // ids stay unique when four stand on one board
  await page.screenshot({ path: path.join(out, `${v}-${n}.png`) });
}
await b.close();
