// The Chrome pictures of the design guide: node scripts/guide-shots.mjs OUT. The real extension on the test pages.
import { chromium } from "playwright";
import { mkdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import os from "node:os";
import path from "node:path";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const out = path.resolve(process.argv[2] || "guide-shots");
mkdirSync(out, { recursive: true });
const src = path.join(root, "src");
const ctx = await chromium.launchPersistentContext(path.join(os.tmpdir(), `momban-guide-${Date.now()}`), {
  channel: "chromium",
  headless: true,
  deviceScaleFactor: 2,
  args: [`--disable-extensions-except=${src}`, `--load-extension=${src}`],
});
const mock = (f) => readFileSync(path.join(root, "test", f), "utf8");
await ctx.route("https://www.linkedin.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock("mock-feed.html") }));
await ctx.route("https://www.youtube.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock("mock-youtube.html") }));
const sw = ctx.serviceWorkers()[0] || (await ctx.waitForEvent("serviceworker"));
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
await wait(1500); // onInstalled done
const min = 60000;
const set = (o) => sw.evaluate((o) => {
  const day = LFL.today();
  return chrome.storage.local.set({ ...o, state: { day, seen: [], ...o.state }, ytState: { day, ...o.ytState } });
}, { paused: false, settings: { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 60, lang: "de" }, momban: { connected: true, at: Date.now(), nachtruhe: "21:45-06:00", limits: {}, pending: [], night: null }, ...o });
const open = async (url, width, height) => {
  const p = await ctx.newPage();
  await p.setViewportSize({ width, height });
  await p.goto(url);
  await wait(1200);
  return p;
};
const popup = `chrome-extension://${new URL(sw.url()).host}/options.html`;
const save = async (p, name, clip) => { await p.screenshot({ path: path.join(out, `${name}.png`), clip }); await p.close(); };
const whole = async (p, name) => save(p, name, await p.evaluate(() => { const r = document.getElementById("root").getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; }));

await set({ state: { usedMs: 7.6 * min, posts: 9 }, ytState: { usedMs: 18.4 * min } });
await whole(await open(popup, 320, 700), "chrome-popup");
await set({ state: { usedMs: 20 * min, posts: 20 }, ytState: { usedMs: 60 * min } });
await whole(await open(popup, 320, 700), "chrome-popup-done");
await save(await open("https://www.linkedin.com/feed/", 1100, 600), "chrome-linkedin", { x: 220, y: 40, width: 660, height: 240 });
await set({ state: { usedMs: 0, posts: 0 }, ytState: { usedMs: 56.67 * min } });
await save(await open("https://www.youtube.com/watch?v=abc", 1100, 600), "chrome-youtube-timer", { x: 0, y: 0, width: 330, height: 55 });
// 62 % of a night that ends at 06:00, whatever time it is
const night = { active: true, until: new Date(Date.now() + 0.38 * 495 * min).toISOString(), until_hm: "06:00" };
const p = await open("https://www.youtube.com/watch?v=abc", 1600, 1000);
await set({ state: { usedMs: 0, posts: 0 }, ytState: { usedMs: 0 }, momban: { connected: true, at: Date.now(), nachtruhe: "21:45-06:00", limits: {}, pending: [], night } });
await wait(2000);
await save(p, "chrome-night");
await ctx.close();
