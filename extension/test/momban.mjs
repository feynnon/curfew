// The extension together with Momban: the real `momban` binary (../../build/momban, built by
// scripts/build.sh) as native messaging host, with its own data folder. Checks the first sync
// (limits adopted, usage reported), changing a limit from the popup through Momban's ratchet, and
// the Nachtruhe block on LinkedIn and YouTube. Chromium finds the host manifest in
// <profile>/NativeMessagingHosts.
import { chromium } from "playwright";
import { readFileSync, writeFileSync, mkdirSync, cpSync, chmodSync, existsSync, realpathSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";
import { createHash } from "node:crypto";

const here = path.dirname(fileURLToPath(import.meta.url));
const bin = path.resolve(here, "../../build/momban");
if (!existsSync(bin)) {
  console.log("FAIL  build/momban missing: run scripts/build.sh first");
  process.exit(1);
}
const stamp = Date.now();
const extDir = path.join(os.tmpdir(), `cfw-ext-${stamp}`);
cpSync(path.resolve(here, "../src"), extDir, { recursive: true });
// Unpacked extension id = first 32 hex digits of sha256(real path), mapped 0-f → a-p.
const extId = [...createHash("sha256").update(realpathSync(extDir)).digest("hex").slice(0, 32)].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");
const dataDir = path.join(os.tmpdir(), `cfw-data-${stamp}`);
mkdirSync(dataDir, { recursive: true });
const profile = path.join(os.tmpdir(), `cfw-profile-${stamp}`);
mkdirSync(path.join(profile, "NativeMessagingHosts"), { recursive: true });
const wrapper = path.join(os.tmpdir(), `cfw-host-${stamp}.sh`);
writeFileSync(wrapper, `#!/bin/sh\nMOMBAN_DIR="${dataDir}" exec "${bin}" "$@"\n`);
chmodSync(wrapper, 0o755);
writeFileSync(
  path.join(profile, "NativeMessagingHosts", "org.momban.host.json"),
  JSON.stringify({ name: "org.momban.host", description: "momban", path: wrapper, type: "stdio", allowed_origins: [`chrome-extension://${extId}/`] })
);
const pad = (n) => String(n).padStart(2, "0");
const hm = (d) => `${pad(d.getHours())}:${pad(d.getMinutes())}`;
const writeConfig = (o) => writeFileSync(path.join(dataDir, "config.json"), JSON.stringify(o));
const readConfig = () => JSON.parse(readFileSync(path.join(dataDir, "config.json"), "utf8"));
// Daytime: the Nachtruhe starts in 3 hours.
const later = new Date(Date.now() + 3 * 3600e3);
const end = new Date(Date.now() + 9 * 3600e3);
writeConfig({ enabled: true, start: hm(later), end: hm(end), words: 400, freeMinutes: 30, warnMinutes: 30, extendMinutes: 5, extendWindowMinutes: 5, dimSeconds: 60, pending: [] });

const mock = readFileSync(path.join(here, "mock-feed.html"), "utf8");
const ytMock = readFileSync(path.join(here, "mock-youtube.html"), "utf8");
let failures = 0;
const check = (name, ok, detail = "") => {
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? "  — " + detail : ""}`);
  if (!ok) failures++;
};
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const ctx = await chromium.launchPersistentContext(profile, {
  channel: "chromium",
  headless: true,
  args: [`--disable-extensions-except=${extDir}`, `--load-extension=${extDir}`],
});
await ctx.route("https://www.linkedin.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: mock }));
await ctx.route("https://www.youtube.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: ytMock }));
const sw = ctx.serviceWorkers()[0] || (await ctx.waitForEvent("serviceworker"));
check("extension id as computed from its path", new URL(sw.url()).host === extId, new URL(sw.url()).host);
for (let i = 0; i < 40; i++) {
  if ((await sw.evaluate(() => chrome.storage.local.get("settings"))).settings) break; // onInstalled done
  await wait(100);
}
await wait(500);
await sw.evaluate(() => chrome.storage.local.set({ settings: { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 60, lang: "de" }, ytState: { day: "x", usedMs: 0 } }));
const sync = () => sw.evaluate(async () => { lastSync = 0; await syncMomban(true); return (await chrome.storage.local.get("momban")).momban; });

let cf = await sync();
check("first sync: connected to Momban", cf?.connected === true, JSON.stringify(cf));
check("first sync: Momban adopted the extension's limits", (() => { const c = readConfig(); return c.youtubeMinutes === 60 && c.linkedinMinutes === 20 && c.linkedinPosts === 20; })(), JSON.stringify(readConfig()));
check("daytime: no night", cf?.night?.active === false);
check("usage reported to Momban", existsSync(path.join(dataDir, "browser.json")) && JSON.parse(readFileSync(path.join(dataDir, "browser.json"), "utf8")).version === "0.6.0");

// popup: lower YouTube (applies now), raise posts (waits 24 h)
const pop = await ctx.newPage();
await pop.goto(`chrome-extension://${extId}/options.html`);
await wait(600);
check("popup shows the Momban connection", !(await pop.isHidden("#cfw")) && /Verbunden mit Momban/.test(await pop.textContent("#cfw")), await pop.textContent("#cfw"));
await pop.click("summary");
await pop.fill("#ytMaxMinutes", "45");
await pop.fill("#maxPosts", "30");
await pop.click("button[type=submit]");
await wait(1500);
const c2 = readConfig();
check("popup: lowering YouTube applies at once in Momban", c2.youtubeMinutes === 45, JSON.stringify(c2));
check("popup: raising posts waits 24 h in Momban", c2.linkedinPosts === 20 && c2.pending?.some((p) => p.field === "linkedinPosts" && p.value === "30"), JSON.stringify(c2.pending));
check("popup: says raising waits", /24 Stunden/.test(await pop.textContent("#msg")), await pop.textContent("#msg"));
const st = (await sw.evaluate(() => chrome.storage.local.get("settings"))).settings;
check("extension now uses Momban's limits", st.ytMaxMinutes === 45 && st.maxPosts === 20 && !("changedDay" in st), JSON.stringify(st));
check("popup lists the waiting change", /Feed-Beiträge → 30/.test(await pop.textContent("#cfwPending")), await pop.textContent("#cfwPending"));
// a raise straight in the extension's storage gets pulled back to Momban's value
await sw.evaluate(() => chrome.storage.local.set({ settings: { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 600, lang: "de" } }));
await sync();
check("raising in Chrome's storage is undone by Momban", (await sw.evaluate(() => chrome.storage.local.get("settings"))).settings.ytMaxMinutes === 45);

// storage reset (reinstall): today's usage comes back from Momban
await sw.evaluate(() => chrome.storage.local.set({ ytState: { day: LFL.today(), usedMs: 1800000 }, state: { day: LFL.today(), usedMs: 60000, posts: 7, seen: [] } }));
await sync();
await sw.evaluate(() => chrome.storage.local.remove(["ytState", "state"]));
await sync();
const back = await sw.evaluate(() => chrome.storage.local.get(["ytState", "state"]));
check("storage reset: Momban gives today's usage back", back.ytState?.usedMs === 1800000 && back.state?.posts === 7, JSON.stringify(back));

// Nachtruhe: started an hour ago
const c3 = readConfig();
c3.start = hm(new Date(Date.now() - 3600e3));
writeConfig(c3);
cf = await sync();
check("night: Momban reports the Nachtruhe", cf?.night?.active === true && cf.night.until_hm === hm(end), JSON.stringify(cf?.night));
const yt = await ctx.newPage();
await yt.goto("https://www.youtube.com/watch?v=abc");
await wait(1500);
check("night: YouTube shows only the notice", await yt.evaluate(() => document.documentElement.classList.contains("cfw-nightmode") && document.getElementById("cfw-night")?.checkVisibility() && !document.querySelector("ytd-app, #content, body > :not(#cfw-night)")?.checkVisibility()));
check("night: YouTube text", (await yt.textContent("#cfw-night p")) === `YouTube ist bis ${hm(end)} zu. Gute Nacht.`, await yt.textContent("#cfw-night p"));
check("night: videos are paused", await yt.evaluate(() => [...document.querySelectorAll("video")].every((v) => v.paused)));
const li = await ctx.newPage();
await li.goto("https://www.linkedin.com/feed/");
await wait(1500);
check("night: the LinkedIn feed shows only the notice", await li.evaluate(() => document.documentElement.classList.contains("cfw-nightmode") && /LinkedIn ist bis/.test(document.getElementById("cfw-night")?.textContent || "")));
await li.goto("https://www.linkedin.com/messaging/");
await wait(1500);
check("night: LinkedIn messaging stays open", await li.evaluate(() => !document.documentElement.classList.contains("cfw-nightmode") && !document.getElementById("cfw-night")));
await pop.reload();
await wait(600);
check("night: popup says so", /Nachtruhe bis/.test(await pop.textContent("#cfw")));
const badge = await sw.evaluate(() => chrome.action.getBadgeText({}));
check("night: toolbar badge", badge === "☾", badge);
// Momban gone mid-night: the block holds until its end
writeFileSync(wrapper, "#!/bin/sh\nexit 1\n");
cf = await sync();
check("Momban unreachable during the night: still blocked", cf?.connected === false && cf.night?.active === true);
await yt.reload();
await wait(1500);
check("Momban unreachable during the night: YouTube still closed", await yt.evaluate(() => document.documentElement.classList.contains("cfw-nightmode")));
// night over (end moved into the past by Momban)
writeFileSync(wrapper, `#!/bin/sh\nMOMBAN_DIR="${dataDir}" exec "${bin}" "$@"\n`);
const c4 = readConfig();
c4.start = hm(later);
writeConfig(c4);
await sync();
await wait(1500);
check("night over: YouTube open again without reload", await yt.evaluate(() => !document.documentElement.classList.contains("cfw-nightmode") && !document.getElementById("cfw-night")));

await ctx.close();
console.log(failures ? `\n${failures} FAILED` : "\nall Momban checks passed");
process.exit(failures ? 1 : 0);
