// Store mode: a copy of src/ with the update_url Chrome adds to every Web Store install.
// Checks that the feed limit still works, that the dev-only live updates stay off, and the English
// texts a new store user gets (this headless browser runs in English; no language chosen).
import { chromium } from "playwright";
import { readFileSync, writeFileSync, appendFileSync, cpSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";

const here = path.dirname(fileURLToPath(import.meta.url));
const extDir = path.join(os.tmpdir(), `lfl-store-${Date.now()}`);
cpSync(path.resolve(here, "../src"), extDir, { recursive: true });
const mf = JSON.parse(readFileSync(path.join(extDir, "manifest.json"), "utf8"));
mf.update_url = "https://clients2.google.com/service/update2/crx";
writeFileSync(path.join(extDir, "manifest.json"), JSON.stringify(mf, null, 2));
const mock = readFileSync(path.join(here, "mock-feed.html"), "utf8");
const ytMock = readFileSync(path.join(here, "mock-youtube.html"), "utf8");

let failures = 0;
const check = (name, ok, detail = "") => {
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? "  — " + detail : ""}`);
  if (!ok) failures++;
};
const ctx = await chromium.launchPersistentContext(path.join(os.tmpdir(), `lfl-store-profile-${Date.now()}`), {
  channel: "chromium",
  headless: true,
  args: [`--disable-extensions-except=${extDir}`, `--load-extension=${extDir}`],
});
await ctx.route("https://www.linkedin.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock }));
await ctx.route("https://www.youtube.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: ytMock }));
const sw = ctx.serviceWorkers()[0] || (await ctx.waitForEvent("serviceworker"));
for (let i = 0; i < 40; i++) {
  if ((await sw.evaluate(() => chrome.storage.local.get("settings"))).settings) break;
  await new Promise((r) => setTimeout(r, 100));
}
await new Promise((r) => setTimeout(r, 500));
const alarm = await sw.evaluate(() => chrome.alarms.get("tick"));
check("store install: badge alarm every minute, no 6 s file polling", alarm?.periodInMinutes === 1, JSON.stringify(alarm));

await sw.evaluate(() => chrome.storage.local.set({ settings: { maxMinutes: 60, maxPosts: 3 }, state: null, paused: false }));
const page = ctx.pages()[0] || (await ctx.newPage());
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(300, 300);
await page.waitForTimeout(1500);
check("store install: name and description in English", (await sw.evaluate(() => chrome.i18n.getMessage("extName"))) === "Feed Limit (LinkedIn + YouTube)");
const barText = await page.textContent("#lfl-bar .lfl-text");
check("English: budget bar", /^Feed today: (1 h|\d+ min) · \d+ posts left$/.test(barText) && (await page.textContent("#lfl-bar .lfl-pause")) === "Lock feed", barText);
for (let i = 0; i < 12; i++) {
  if (await page.evaluate(() => document.documentElement.classList.contains("lfl-locked"))) break;
  await page.mouse.move(300 + i, 400);
  await page.evaluate(() => document.querySelector("main").scrollBy(0, 520));
  await page.waitForTimeout(400);
}
check("store install: feed limit works", await page.evaluate(() => document.documentElement.classList.contains("lfl-locked") && !!document.getElementById("lfl-lock")));
check("English: lock card", (await page.textContent("#lfl-lock h2")) === "Done with the feed for today." && /Messaging/.test(await page.textContent("#lfl-lock")));
const extId = new URL(sw.url()).host;
const pop = await ctx.newPage();
await pop.goto(`chrome-extension://${extId}/options.html`);
await pop.waitForTimeout(500);
check("English: popup", (await pop.textContent("h1")) === "LinkedIn feed today" && /midnight/.test(await pop.textContent(".note")) && (await pop.inputValue("#lang")) === "auto");
await pop.click("summary");
await pop.selectOption("#lang", "de");
await pop.waitForTimeout(600);
check("language switch to German: popup", (await pop.textContent("h1")) === "LinkedIn-Feed heute");
await page.bringToFront();
await page.waitForTimeout(1300);
check("language switch to German: lock card on the open page", (await page.textContent("#lfl-lock h2")) === "Feed für heute erledigt.");
await pop.selectOption("#lang", "auto");
await pop.close();
const yt = await ctx.newPage();
await yt.goto("https://www.youtube.com/");
await yt.waitForTimeout(1200);
check("English: YouTube notice", /^No recommended feed\./.test(await yt.textContent("#yfl-home")), await yt.textContent("#yfl-home"));
await yt.close();

// A changed file on disk must not be picked up (store installs update only via the store).
const before = (await sw.evaluate(() => chrome.storage.local.get("liveHash"))).liveHash;
appendFileSync(path.join(extDir, "content.css"), "\n/* changed */\n");
await page.waitForTimeout(8000);
const after = (await sw.evaluate(() => chrome.storage.local.get("liveHash"))).liveHash;
check("store install: no live re-injection from disk", before && before === after);

await ctx.close();
console.log(failures ? `\n${failures} FAILED` : "\nall store checks passed");
process.exit(failures ? 1 : 0);
