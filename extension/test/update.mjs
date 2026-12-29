// From curfew to Momban in a running Chrome: the extension as it was before the rename (from git) gets the new
// files under its feet, as after a commit on main, while the app is still the old one, gone, or already new.
// The usage must survive and a running night must hold in every order.
// OLD_BIN=<path> uses a real old `curfew` as the old app; without it build/momban answers under the old host name.
import { chromium } from "playwright";
import { readFileSync, writeFileSync, mkdirSync, cpSync, chmodSync, rmSync, mkdtempSync, realpathSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";
import { createHash } from "node:crypto";

const BEFORE = "dbe506d"; // the last commit with the old name
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "../..");
const bin = path.join(root, "build/momban");
const dir = realpathSync(mkdtempSync(path.join(os.tmpdir(), "momban-update-")));
const at = (...p) => path.join(dir, ...p);
try {
  writeFileSync(at("old.tar"), execFileSync("git", ["-C", root, "archive", BEFORE, "extension/src"], { maxBuffer: 1 << 26, stdio: ["ignore", "pipe", "ignore"] }));
  execFileSync("tar", ["-x", "-C", dir, "-f", at("old.tar")], { stdio: "ignore" });
} catch {
  console.log(`SKIPPED: commit ${BEFORE} is not in this clone, so there is no old extension to update`);
  process.exit(0);
}
let failures = 0;
const check = (name, ok, detail = "") => {
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${ok ? "" : "  — " + detail}`);
  if (!ok) failures++;
};
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const ext = at("ext");
const load = (src) => { mkdirSync(ext, { recursive: true }); execFileSync("rsync", ["-a", "--delete", "--checksum", src + "/", ext + "/"]); };
load(at("extension/src"));
const id = [...createHash("sha256").update(ext).digest("hex").slice(0, 32)].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");

// A night that began an hour ago.
const hm = (d) => `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
mkdirSync(at("data"));
writeFileSync(at("data/config.json"), JSON.stringify({ enabled: true, start: hm(new Date(Date.now() - 3600e3)), end: hm(new Date(Date.now() + 6 * 3600e3)), words: 400, freeMinutes: 30, warnMinutes: 30, extendMinutes: 5, extendWindowMinutes: 5, dimSeconds: 60, pending: [], youtubeMinutes: 60 }));
const hosts = at("profile/NativeMessagingHosts");
mkdirSync(hosts, { recursive: true });
function app(names) { // which host names answer; each writes down that it was asked
  for (const n of ["org.curfew.host", "org.momban.host"]) {
    rmSync(path.join(hosts, n + ".json"), { force: true });
    if (!names.includes(n)) continue;
    const old = n === "org.curfew.host" && names.length === 1 && process.env.OLD_BIN;
    writeFileSync(at(n), `#!/bin/sh\necho ${n} >> "${at("asked")}"\nCURFEW_DIR="${at("data")}" exec "${old || bin}" "$@"\n`);
    chmodSync(at(n), 0o755);
    writeFileSync(path.join(hosts, n + ".json"), JSON.stringify({ name: n, description: "test", path: at(n), type: "stdio", allowed_origins: [`chrome-extension://${id}/`] }));
  }
}
const asked = () => { try { return readFileSync(at("asked"), "utf8").trim().split("\n").at(-1); } catch { return "nobody"; } };

app(["org.curfew.host"]);
const ctx = await chromium.launchPersistentContext(at("profile"), { channel: "chromium", headless: true, args: [`--disable-extensions-except=${ext}`, `--load-extension=${ext}`] });
await ctx.route("https://www.youtube.com/**", (r) => r.fulfill({ status: 200, contentType: "text/html", body: readFileSync(path.join(here, "mock-youtube.html"), "utf8") }));
if (!ctx.serviceWorkers().length) await ctx.waitForEvent("serviceworker");
// Without developer mode Chrome turns an unpacked extension off when it reloads itself.
const manage = await ctx.newPage();
await manage.goto("chrome://extensions");
await manage.evaluate(() => chrome.developerPrivate.updateProfileConfiguration({ inDeveloperMode: true }));
await manage.close();
// A page of the extension's own to read its storage; every reload of the extension closes it.
let page = null;
async function stored() {
  for (let i = 0; i < 20; i++) {
    try {
      if (!page || page.isClosed()) { page = await ctx.newPage(); await page.goto(`chrome-extension://${id}/options.html`, { timeout: 5000 }); }
      return await page.evaluate(() => chrome.storage.local.get(null));
    } catch { await page?.close().catch(() => {}); page = null; await wait(500); }
  }
  return {};
}
async function until(ok, seconds = 50) { let s; for (let i = 0; i < seconds * 2; i++) { s = await stored(); if (ok(s)) return s; await wait(500); } return s; }
const brief = (s) => JSON.stringify({ curfew: s.curfew, momban: s.momban, ytState: s.ytState });
const tab = await ctx.newPage();
async function closed() { await tab.goto("https://www.youtube.com/watch?v=abc"); await wait(1500); return tab.evaluate(() => !!document.getElementById("cfw-night")?.checkVisibility() && !document.querySelector("ytd-app")?.checkVisibility()); }

let s = await until((s) => s.curfew?.connected && s.settings);
check("before: old extension and old app are connected, the night runs", s.curfew?.connected && s.curfew.night?.active, brief(s));
await page.evaluate(() => chrome.storage.local.set({ ytState: { day: LFL.today(), usedMs: 1234000 }, settings: { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 60, lang: "de" }, health: {} }));
check("before: YouTube is closed", await closed());

app([]);
load(path.join(root, "extension/src"));
s = await until((s) => s.momban);
check("new extension, app silent: the night is carried over", s.momban?.night?.active && !("curfew" in s), brief(s));
check("new extension, app silent: usage and settings survive", s.ytState?.usedMs === 1234000 && s.settings?.lang === "de" && s.settings?.ytMaxMinutes === 60, brief(s));
check("new extension, app silent: YouTube stays closed", await closed());

app(["org.curfew.host"]);
s = await until((s) => s.momban?.connected);
check("new extension, old app: connected under the old host name", s.momban?.connected && s.momban.night?.active && asked() === "org.curfew.host", asked() + brief(s));

app(["org.curfew.host", "org.momban.host"]);
rmSync(at("asked"), { force: true });
for (let i = 0; i < 80 && asked() === "nobody"; i++) await wait(500);
s = await stored();
check("new extension, new app: connected under the new host name", s.momban?.connected && asked() === "org.momban.host", asked() + brief(s));
check("new extension, new app: YouTube still closed, usage still there", (await closed()) && s.ytState?.usedMs === 1234000, brief(s));

rmSync(at("asked"), { force: true });
load(at("extension/src"));
s = await until((s) => s.curfew?.connected);
check("old extension, new app: connected under the old host name", s.curfew?.connected && s.curfew.night?.active && asked() === "org.curfew.host", asked() + brief(s));
check("old extension, new app: usage still there, YouTube closed", s.ytState?.usedMs === 1234000 && (await closed()), brief(s));

await ctx.close();
rmSync(dir, { recursive: true, force: true });
console.log(failures ? `\n${failures} FAILED` : "\nall update checks passed");
process.exit(failures ? 1 : 0);
