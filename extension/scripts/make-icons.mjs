// Renders src/icons/{16,32,48,128}.png from one SVG. Run: node scripts/make-icons.mjs
import { chromium } from "playwright";
import path from "node:path";
import { fileURLToPath } from "node:url";
const out = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../src/icons");
// Dark tile, three feed lines; the last one is cut short: the feed with an end.
const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
  <rect x="4" y="4" width="120" height="120" rx="28" fill="#1d1d1b"/>
  <rect x="28" y="32" width="72" height="14" rx="7" fill="#f4f2ee"/>
  <rect x="28" y="57" width="72" height="14" rx="7" fill="#f4f2ee"/>
  <rect x="28" y="82" width="34" height="14" rx="7" fill="#5fbf96"/>
</svg>`;
const browser = await chromium.launch();
const page = await browser.newPage();
for (const s of [16, 32, 48, 128]) {
  await page.setViewportSize({ width: s, height: s });
  await page.setContent(`<html><body style="margin:0;background:transparent">${svg.replace("<svg ", `<svg width="${s}" height="${s}" `)}</body></html>`);
  await page.screenshot({ path: `${out}/${s}.png`, omitBackground: true });
}
await browser.close();
console.log("icons written to", out);
