// Renders the Chrome Web Store images into store/<lang>/: three 1280x800 screenshots and the 440x280 promo tile.
// The pictures inside are real renders of the extension (popup, lock card, YouTube notice) on the
// local mock pages; no real LinkedIn/YouTube, no account data. Run: node scripts/store-assets.mjs [de|en] (both if none)
import { chromium } from "playwright";
import { readFileSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const TEXT = {
  de: {
    s1: ["1-tagesbudget.png", "20 Minuten Feed am Tag. Dann ist Schluss.", "Das Tagesbudget zählt nur aktive Zeit im LinkedIn-Feed – oder 20 Beiträge, je nachdem was zuerst kommt.",
      ["Timer immer sichtbar an der Toolbar", "Feed jederzeit selbst sperren", "Wieder freigeben, solange Budget übrig ist", "Ab Mitternacht ein neues Budget"]],
    s2: ["2-feed-zu.png", "Feed weg. Nachrichten und Jobs bleiben.", "Ist das Budget aufgebraucht, verschwindet nur der Feed. Nachrichten, Profile, Jobs, Suche und Benachrichtigungen funktionieren weiter."],
    s3: ["3-youtube.png", "YouTube ohne Empfehlungs-Feed und ohne Shorts.", "Die Startseite bleibt leer. Suche, Abos und Kanäle zeigen alles – neben Videos höchstens 5 Vorschläge, nur 30 Kommentare.",
      ["Suche: alles", "Abos: alles", "Kanäle: alles", "Shorts: nie"]],
    promo: ["Feed-Limit", "20 Minuten Feed am Tag.<br>Nachrichten bleiben frei."],
  },
  en: {
    s1: ["1-daily-budget.png", "20 minutes of feed a day. Then it's over.", "The daily budget counts only active time in the LinkedIn feed – or 20 posts, whichever comes first.",
      ["Timer always visible in the toolbar", "Lock the feed yourself at any time", "Unlock it while budget is left", "A fresh budget at midnight"]],
    s2: ["2-feed-gone.png", "Feed gone. Messages and jobs stay.", "Once the budget is used up, only the feed disappears. Messaging, profiles, jobs, search and notifications keep working."],
    s3: ["3-youtube.png", "YouTube without the recommended feed or Shorts.", "The home page stays empty. Search, subscriptions and channels show everything – at most 5 suggestions next to a video, only 30 comments.",
      ["Search: all", "Subscriptions: all", "Channels: all", "Shorts: never"]],
    promo: ["Feed Limit", "20 minutes of feed a day.<br>Messages stay free."],
  },
};
const langs = process.argv[2] ? [process.argv[2]] : ["de", "en"];
for (const lang of langs) {
const T = TEXT[lang];
const out = path.join(root, "store", lang);
mkdirSync(out, { recursive: true });
const src = path.join(root, "src");
const ctx = await chromium.launchPersistentContext(path.join(os.tmpdir(), `lfl-assets-${Date.now()}`), {
  channel: "chromium",
  headless: true,
  deviceScaleFactor: 2,
  args: [`--disable-extensions-except=${src}`, `--load-extension=${src}`],
});
const mock = (f) => readFileSync(path.join(root, "test", f), "utf8");
await ctx.route("https://www.linkedin.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock("mock-feed.html") }));
await ctx.route("https://www.youtube.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock("mock-youtube.html") }));
const sw = ctx.serviceWorkers()[0] || (await ctx.waitForEvent("serviceworker"));
const extId = new URL(sw.url()).host;
for (let i = 0; i < 40; i++) {
  if ((await sw.evaluate(() => chrome.storage.local.get("settings"))).settings) break;
  await new Promise((r) => setTimeout(r, 100));
}
const day = await sw.evaluate(() => {
  const d = new Date(), p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
});
const shot = async (el) => "data:image/png;base64," + (await el.screenshot()).toString("base64");

// Popup with 12:34 left.
await sw.evaluate(({ day, lang }) => chrome.storage.local.set({
  settings: { maxMinutes: 20, maxPosts: 20, lang }, paused: false,
  state: { day, usedMs: (7 * 60 + 26) * 1000, posts: 9, seen: [] },
}), { day, lang });
const pop = await ctx.newPage();
await pop.setViewportSize({ width: 340, height: 230 });
await pop.goto(`chrome-extension://${extId}/options.html`);
await pop.waitForTimeout(400);
await pop.evaluate(() => (document.querySelector("details") || {}).open = false);
const popupImg = await shot(pop);

// Lock card: budget used up.
await sw.evaluate((day) => chrome.storage.local.set({ state: { day, usedMs: 20 * 60000, posts: 20, seen: [] } }), day);
const li = await ctx.newPage();
await li.setViewportSize({ width: 1100, height: 600 });
await li.goto("https://www.linkedin.com/feed/");
await li.waitForSelector("#lfl-lock");
await li.waitForTimeout(500);
const lockImg = await shot(await li.$("#lfl-lock"));

// YouTube home notice.
const yt = await ctx.newPage();
await yt.setViewportSize({ width: 900, height: 400 });
await yt.goto("https://www.youtube.com/");
await yt.waitForSelector("#yfl-home");
await yt.waitForTimeout(500);
const ytImg = await shot(await yt.$("#yfl-home"));

const icon = "data:image/png;base64," + readFileSync(path.join(src, "icons/128.png")).toString("base64");
const frame = (title, sub, body) => `<!doctype html><html><head><meta charset="utf-8"><style>
  *{box-sizing:border-box} body{margin:0;width:1280px;height:800px;background:#f4f2ee;font-family:-apple-system,"Helvetica Neue",Arial,sans-serif;color:#1d1d1b;
  display:flex;flex-direction:column;align-items:center;padding:80px 90px 0}
  h1{font-size:50px;line-height:1.12;margin:0;text-align:center;letter-spacing:-.5px;font-weight:700}
  p{font-size:23px;color:#5c5a55;margin:20px 0 52px;text-align:center;max-width:960px;line-height:1.4}
  .shot{background:#fff;border-radius:14px;box-shadow:0 18px 50px rgba(0,0,0,.13);overflow:hidden}
  .shot img{display:block}
  ul{list-style:none;padding:0;margin:0;font-size:24px;line-height:1.5}
  li::before{content:"–  ";color:#1d6b4f;font-weight:700}
  .row{display:flex;gap:54px;align-items:center}
</style></head><body><h1>${title}</h1><p>${sub}</p>${body}</body></html>`;

const bullets = (items, style = "") => `<ul style="${style}">${items.map((i) => `<li>${i}</li>`).join("")}</ul>`;
const slides = [
  [T.s1[0], T.s1[1], T.s1[2], `<div class="row"><div class="shot"><img src="${popupImg}" width="340"></div>${bullets(T.s1[3])}</div>`],
  [T.s2[0], T.s2[1], T.s2[2], `<div class="shot" style="padding:10px"><img src="${lockImg}" width="660"></div>`],
  [T.s3[0], T.s3[1], T.s3[2], `<div class="shot" style="padding:34px 40px"><img src="${ytImg}" width="660"></div>
    ${bullets(T.s3[3], "margin-top:44px;display:flex;gap:42px")}`],
];
const page = await ctx.newPage();
await page.setViewportSize({ width: 1280, height: 800 });
for (const [file, t, s, b] of slides) {
  await page.setContent(frame(t, s, b));
  await page.waitForTimeout(200);
  await page.screenshot({ path: path.join(out, file), scale: "css" });
}
// Small promo tile 440x280.
await page.setViewportSize({ width: 440, height: 280 });
await page.setContent(`<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0;width:440px;height:280px;background:#1d1d1b;
  display:flex;align-items:center;gap:22px;padding:0 34px;box-sizing:border-box;font-family:-apple-system,'Helvetica Neue',Arial,sans-serif">
  <img src="${icon}" width="92" height="92" style="border-radius:20px;outline:2px solid #3a3a37">
  <div style="color:#f4f2ee"><div style="font-size:38px;font-weight:700;letter-spacing:-.5px">${T.promo[0]}</div>
  <div style="font-size:18px;color:#c9c6bf;margin-top:8px;line-height:1.35">${T.promo[1]}</div></div></body></html>`);
await page.screenshot({ path: path.join(out, "promo-440x280.png"), scale: "css" });
await ctx.close();
console.log("store images written to", out);
}
