// Headless end-to-end test: loads the real extension into Chromium and serves a local copy of
// LinkedIn's feed structure for every https://www.linkedin.com/* request. No real LinkedIn, no cookies.
import { chromium } from "playwright";
import { readFileSync, writeFileSync, mkdirSync, rmSync, cpSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";

const here = path.dirname(fileURLToPath(import.meta.url));
// Load a temporary copy of src/, so the live-update test can change files under the running extension.
const extDir = path.join(os.tmpdir(), `lfl-ext-${Date.now()}`);
cpSync(path.resolve(here, "../src"), extDir, { recursive: true });
const mock = readFileSync(path.join(here, "mock-feed.html"), "utf8");
const ytMock = readFileSync(path.join(here, "mock-youtube.html"), "utf8");
const outDir = path.join(here, "out");
mkdirSync(outDir, { recursive: true });

let failures = 0;
const check = (name, ok, detail = "") => {
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? "  — " + detail : ""}`);
  if (!ok) failures++;
};

const userDir = path.join(os.tmpdir(), `lfl-profile-${Date.now()}`);
const ctx = await chromium.launchPersistentContext(userDir, {
  channel: "chromium",
  headless: true,
  viewport: { width: 1280, height: 900 },
  args: [`--disable-extensions-except=${extDir}`, `--load-extension=${extDir}`, "--autoplay-policy=no-user-gesture-required"],
});
// The served pages can be swapped for "rebuilt" variants (section 12: robustness).
let liBody = mock;
let ytBody = ytMock;
await ctx.route("https://www.linkedin.com/**", (route) =>
  route.fulfill({ status: 200, contentType: "text/html", body: liBody })
);
await ctx.route("https://www.youtube.com/**", (route) =>
  route.fulfill({ status: 200, contentType: "text/html", body: ytBody })
);
const sw = ctx.serviceWorkers()[0] || (await ctx.waitForEvent("serviceworker"));
const extId = new URL(sw.url()).host;
// Let onInstalled write its defaults first, so it can't overwrite the test settings.
for (let i = 0; i < 40; i++) {
  if ((await sw.evaluate(() => chrome.storage.local.get("settings"))).settings) break;
  await new Promise((r) => setTimeout(r, 100));
}
// This suite checks the German texts (the headless browser itself runs in English; test/store.mjs checks English).
const setStore = (obj) =>
  sw.evaluate((o) => chrome.storage.local.set(o), obj.settings ? { ...obj, settings: { lang: "de", ...obj.settings } } : obj);
const getStore = () => sw.evaluate(() => chrome.storage.local.get(null));
await setStore({ settings: { ...((await sw.evaluate(() => chrome.storage.local.get("settings"))).settings) } });
const today = () => sw.evaluate(() => {
  const d = new Date(), p = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
});

const page = ctx.pages()[0] || (await ctx.newPage());
await page.emulateMedia({ colorScheme: "dark" }); // like the dev Mac: OS dark, LinkedIn light
const status = () =>
  page.evaluate(() => ({
    locked: document.documentElement.classList.contains("lfl-locked"),
    badge: document.querySelector("#lfl-bar .lfl-text")?.textContent || null,
    badges: document.querySelectorAll("#lfl-bar").length,
    mode: document.getElementById("lfl-lock")?.dataset.mode || null,
    card: !!document.getElementById("lfl-lock"),
    feedVisible: (() => {
      const f = document.querySelector('[data-testid="mainFeed"]');
      return !!f && getComputedStyle(f).display !== "none";
    })(),
    mainOverflow: getComputedStyle(document.querySelector("main")).overflowY,
    path: location.pathname,
  }));
const activeScroll = async (px = 600) => {
  await page.mouse.move(400 + Math.random() * 50, 400);
  await page.evaluate((d) => document.querySelector("main").scrollBy(0, d), px);
};
const waitFor = async (fn, ms = 15000) => {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) {
    if (await fn()) return true;
    await page.waitForTimeout(250);
  }
  return false;
};

// ---- 1. Post limit ----------------------------------------------------------------------
await setStore({ settings: { maxMinutes: 60, maxPosts: 5 }, state: null, paused: false });
await page.goto("https://www.linkedin.com/feed/");
await page.bringToFront();
await page.mouse.move(300, 300);
await page.waitForTimeout(1500);
let s = await status();
check("budget bar shows on feed", !!s.badge && /^Feed heute: noch \d+ min( \d\d s)? · \d+ Beiträge$/.test(s.badge), s.badge);
check("feed: right-hand rail (puzzles, suggestions, ads) hidden, left rail stays", await page.evaluate(() =>
  getComputedStyle(document.getElementById("right-rail")).visibility === "hidden" && getComputedStyle(document.getElementById("left-rail")).visibility === "visible"));
check("budget bar sits directly above the feed list", await page.evaluate(() => document.getElementById("lfl-bar").nextElementSibling?.matches('[data-testid="mainFeed"]')));
check("feed not locked at start", !s.locked && s.feedVisible);
await page.screenshot({ path: path.join(outDir, "1-feed-bar.png") });
await page.evaluate(() => document.querySelector("main").scrollBy(0, 1500));
await page.waitForTimeout(300);
const stick = await page.evaluate(() => {
  const bar = document.getElementById("lfl-bar").getBoundingClientRect();
  const main = document.querySelector("main").getBoundingClientRect();
  return { barTop: Math.round(bar.top), mainTop: Math.round(main.top), h: Math.round(bar.height) };
});
check("budget bar stays at the top while scrolling (sticky)", Math.abs(stick.barTop - stick.mainTop) <= 2 && stick.h > 30, JSON.stringify(stick));
await page.screenshot({ path: path.join(outDir, "1b-feed-bar-scrolled.png") });
await page.evaluate(() => document.querySelector("main").scrollTo(0, 0));

for (let i = 0; i < 12 && !(await status()).locked; i++) {
  await activeScroll(520);
  await page.waitForTimeout(400);
}
s = await status();
let st = (await getStore()).state;
check("locks after 5 posts", s.locked && st.posts >= 5, `posts=${st.posts}`);
check("feed list hidden", !s.feedVisible);
check("lock card shown", s.card);
check("feed no longer scrollable", s.mainOverflow === "hidden", s.mainOverflow);
check("badge gone when locked", s.badge === null);
const cardTop = await page.evaluate(() => document.getElementById("lfl-lock").getBoundingClientRect().top);
check("lock notice in view after locking mid-scroll", cardTop >= 0 && cardTop < 400, `top=${cardTop}`);
await page.evaluate(() => document.querySelector("main").scrollBy(0, 600)); // momentum after the lock
await page.waitForTimeout(1300);
const cardTop2 = await page.evaluate(() => document.getElementById("lfl-lock").getBoundingClientRect().top);
check("notice stays in view when scrolling continues after the lock", cardTop2 >= 0 && cardTop2 < 400, `top=${cardTop2}`);
check("light LinkedIn = light card (even if the OS is dark)", await page.evaluate(() => getComputedStyle(document.getElementById("lfl-lock")).backgroundColor) === "rgb(255, 255, 255)");
await page.screenshot({ path: path.join(outDir, "2-locked.png") });

// ---- 2. Messaging / Jobs stay usable (SPA navigation) -----------------------------------
await page.click("#nav-messaging");
await page.waitForTimeout(1300);
s = await status();
check("messaging reachable via SPA nav", s.path === "/messaging/" && !s.locked && !s.card && s.badge === null, JSON.stringify(s));
check("messaging scrollable", s.mainOverflow === "auto", s.mainOverflow);
await page.screenshot({ path: path.join(outDir, "3-messaging.png") });
await page.goto("https://www.linkedin.com/jobs/");
await page.waitForTimeout(1300);
s = await status();
check("jobs page untouched", !s.locked && !s.card && s.badge === null);
await page.goto("https://www.linkedin.com/feed/update/urn:li:activity:123/");
await page.waitForTimeout(1300);
s = await status();
check("single post link (from notifications) untouched", !s.locked && !s.card);

// ---- 3. Lock survives reload and SPA return --------------------------------------------
await page.goto("https://www.linkedin.com/feed/");
await page.waitForTimeout(1300);
s = await status();
check("still locked after reload", s.locked && s.card && !s.feedVisible);
await page.click("#nav-jobs");
await page.waitForTimeout(1200);
await page.goBack();
await page.waitForTimeout(1300);
s = await status();
check("locked again after SPA back to feed", s.locked && s.path === "/feed/");

// ---- 4. Raising the limit today does not unlock (options page) --------------------------
const opt = await ctx.newPage();
await opt.goto(`chrome-extension://${extId}/options.html`);
await opt.click("summary");
await opt.fill("#maxPosts", "100");
await opt.click('button[type="submit"]');
await opt.waitForTimeout(500);
const optMsg = await opt.textContent("#msg");
await opt.close();
await page.bringToFront();
await page.waitForTimeout(1300);
s = await status();
check("raising limit today keeps feed locked", s.locked, optMsg);

// ---- 5. Midnight: yesterday's state is ignored ------------------------------------------
await setStore({
  settings: { maxMinutes: 60, maxPosts: 5 },
  state: { day: "2000-01-01", usedMs: 999999999, posts: 999, seen: [] },
});
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(310, 310);
await page.waitForTimeout(1500);
s = await status();
check("new day = fresh budget", !s.locked && s.feedVisible && /Feed heute: noch (60:00|59:5\d) Min\. · [345] Beiträge/.test(s.badge || ""), s.badge);

// ---- 6. Time limit (6 seconds) ----------------------------------------------------------
await setStore({ settings: { maxMinutes: 0.1, maxPosts: 1000 }, state: null });
await page.goto("https://www.linkedin.com/feed/");
let locked = false;
const t0 = Date.now();
while (Date.now() - t0 < 15000) {
  await page.mouse.move(300 + Math.random() * 100, 300);
  await page.waitForTimeout(500);
  if ((await status()).locked) { locked = true; break; }
}
st = (await getStore()).state;
check("locks after time budget", locked, `after ${((Date.now() - t0) / 1000).toFixed(1)}s, usedMs=${st.usedMs}`);

// ---- 7. No input = no time counted (headless reports every tab as visible+focused, so the
// background-tab case is checked in real Chrome; here we test the idle gate with 2 s idle) ----
await setStore({ settings: { maxMinutes: 60, maxPosts: 1000, idleSeconds: 2 }, state: { day: await today(), usedMs: 0, posts: 0, seen: [] } });
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(320, 320);
await page.waitForTimeout(6000); // ~2 s counted, then idle; pending write lands
const mid = (await getStore()).state.usedMs;
await page.waitForTimeout(6000);
const after = (await getStore()).state.usedMs;
check("idle feed tab stops counting", mid > 0 && mid <= 4000 && after === mid, `counted ${mid}ms, then +${after - mid}ms while idle`);
await page.mouse.move(400, 420);
await page.waitForTimeout(4500);
const resumed = (await getStore()).state.usedMs;
check("counting resumes on input", resumed > after, `+${resumed - after}ms`);


// ---- 8. Lock by hand, unlock while budget is left ---------------------------------------
await setStore({ settings: { maxMinutes: 60, maxPosts: 1000 }, state: { day: await today(), usedMs: 0, posts: 0, seen: [] }, paused: false });
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(330, 330);
await page.waitForTimeout(1500);
await page.click("#lfl-bar .lfl-pause");
await page.waitForTimeout(800);
s = await status();
check("'Sperren' locks the feed", s.locked && s.mode === "paused" && !s.feedVisible && s.mainOverflow === "hidden", JSON.stringify({ locked: s.locked, mode: s.mode }));
check("toolbar badge shows 'aus' when locked by hand", (await sw.evaluate(() => chrome.action.getBadgeText({}))) === "aus");
const pausedAt = (await getStore()).state.usedMs;
for (let i = 0; i < 8; i++) { await page.mouse.move(300 + i * 10, 300); await page.waitForTimeout(500); }
check("locked time does not count", (await getStore()).state.usedMs === pausedAt, `${pausedAt} → ${(await getStore()).state.usedMs}`);
await page.reload();
await page.waitForTimeout(1300);
check("hand lock survives reload", (await status()).mode === "paused");
await page.click("#lfl-lock .lfl-unpause");
await page.waitForTimeout(800);
s = await status();
check("'Feed wieder freigeben' unlocks", !s.locked && s.feedVisible && !!s.badge, s.badge);
await page.screenshot({ path: path.join(outDir, "4-unlocked-again.png") });

// ---- 9. Toolbar badge + popup -------------------------------------------------------------
await page.mouse.move(340, 340);
await page.waitForTimeout(1500);
const badgeText = await sw.evaluate(() => chrome.action.getBadgeText({}));
check("toolbar badge shows minutes left", /^(60|59)$/.test(badgeText), badgeText);
const pop = await ctx.newPage();
await pop.setViewportSize({ width: 340, height: 300 });
await pop.goto(`chrome-extension://${extId}/options.html`);
await pop.waitForTimeout(600);
check("popup shows timer", /^\d+ min( \d\d s)?$/.test((await pop.textContent("#timer")).trim()), await pop.textContent("#timer"));
await pop.screenshot({ path: path.join(outDir, "5-popup-open.png") });
await pop.click("#toggle");
await pop.waitForTimeout(600);
check("popup button locks feed", (await getStore()).paused === true && (await pop.textContent("#toggle")) === "Feed wieder freigeben");
await pop.screenshot({ path: path.join(outDir, "6-popup-paused.png") });
await pop.click("#toggle");
await pop.waitForTimeout(600);
check("popup button unlocks feed", (await getStore()).paused === false);
// Budget used up: no unlocking, by popup or anywhere.
await setStore({ state: { day: await today(), usedMs: 60 * 60000, posts: 0, seen: [] }, paused: true });
await pop.waitForTimeout(1200);
check("popup cannot unlock when budget is used up", await pop.isDisabled("#toggle"));
check("toolbar badge shows 'zu' when used up", (await sw.evaluate(() => chrome.action.getBadgeText({}))) === "zu");
await pop.screenshot({ path: path.join(outDir, "7-popup-done.png") });
await pop.close();
await page.bringToFront();
await page.waitForTimeout(1200);
s = await status();
check("used-up lock shows no unlock button", s.mode === "done" && !(await page.$("#lfl-lock .lfl-unpause")));


// ---- 11. YouTube: no general feed, no Shorts; search, subscriptions, channels complete ----
const yt = await ctx.newPage();
const vis = (sel) => yt.evaluate((s) => { const e = document.querySelector(s); return !!e && e.checkVisibility(); }, sel);
await yt.goto("https://www.youtube.com/");
await yt.waitForTimeout(1200);
check("YT home: recommendation grid hidden", !(await vis("#home-grid")) && !(await vis("#home-chips")));
check("YT home: notice with link to subscriptions", await vis("#yfl-home") && (await yt.textContent("#yfl-home")).includes("Abos"));
check("YT: Shorts entry in the menu hidden", !(await vis("#g-shorts")) && (await vis("#g-subs")));
await yt.screenshot({ path: path.join(outDir, "8-youtube-home.png") });
await yt.click("#yfl-home a"); // SPA navigation, like YouTube
await yt.waitForTimeout(800);
check("YT subscriptions: videos visible", (await vis("#subs-grid")) && (await yt.locator(".vid").count()) === 2 && (await vis(".vid")));
check("YT subscriptions: Shorts shelf hidden", !(await vis("#subs-shorts")));
check("YT: notice gone outside home", !(await vis("#yfl-home")));
await yt.goto("https://www.youtube.com/results?search_query=x");
await yt.waitForTimeout(1200);
check("YT search: normal results visible", await vis("#r-video"));
check("YT search: Shorts shelf and Short results hidden", !(await vis("#r-shorts-shelf")) && !(await vis("#r-short")));
check("YT search: 'Shorts' filter chip hidden, others stay", !(await vis("#chip-shorts")) && (await vis("#chip-all")));
await yt.goto("https://www.youtube.com/@somechannel");
await yt.waitForTimeout(1200);
check("YT channel: videos visible, Shorts tab and shelves hidden", (await vis("#ch-videos")) && (await vis("#tab-videos")) && !(await vis("#tab-shorts")) && !(await vis("#ch-shorts")) && !(await vis("#ch-reel")));
await yt.goto("https://www.youtube.com/watch?v=1");
await yt.waitForTimeout(1200);
check("YT watch: video and comments stay", (await vis("#player")) && (await vis("#comments")));
const shown = await yt.evaluate(() => [...document.querySelectorAll("#related yt-lockup-view-model")].filter((e) => e.checkVisibility()).map((e) => e.dataset.id).join(","));
check("YT watch: exactly the first 5 real videos next to it (no mix, no Short)", shown === "s1,s2,s3,s4,s5", shown);
check("YT watch: no ad, no topic chips, no loading more", !(await vis("#sug-ad")) && !(await vis("#sug-chips")) && !(await vis("#sug-more")));
check("YT watch: theater mode switched on", await yt.evaluate(() => document.querySelector("ytd-watch-flexy").hasAttribute("theater")));
const cm = await yt.evaluate(() => ({
  shown: [...document.querySelectorAll("ytd-comment-thread-renderer")].filter((e) => e.checkVisibility()).length,
  more: document.getElementById("cmt-more").checkVisibility(),
  note: document.getElementById("yfl-comments-end")?.checkVisibility() || false,
}));
check("YT watch: only the first 30 comments, nothing loads after them", cm.shown === 30 && !cm.more && cm.note, JSON.stringify(cm));
await yt.click(".ytp-size-button"); // you switch it off for this video
await yt.waitForTimeout(1500);
check("YT watch: theater off by hand stays off for this video", await yt.evaluate(() => !document.querySelector("ytd-watch-flexy").hasAttribute("theater")));
await yt.goto("https://www.youtube.com/watch?v=2");
await yt.waitForTimeout(1200);
check("YT watch: next video starts in theater mode again", await yt.evaluate(() => document.querySelector("ytd-watch-flexy").hasAttribute("theater")));
await yt.goto("https://www.youtube.com/watch?v=few");
await yt.waitForTimeout(1200);
const few = await yt.evaluate(() => ({
  shown: [...document.querySelectorAll("ytd-comment-thread-renderer")].filter((e) => e.checkVisibility()).length,
  more: document.getElementById("cmt-more").checkVisibility(),
  note: !!document.getElementById("yfl-comments-end"),
}));
check("YT watch: under 30 comments loaded, YouTube may load more", few.shown === 12 && few.more && !few.note, JSON.stringify(few));
await yt.goto("https://www.youtube.com/shorts/abc");
await yt.waitForURL("**/feed/subscriptions", { timeout: 5000 }).catch(() => {});
check("YT: /shorts/ link leads to subscriptions", new URL(yt.url()).pathname === "/feed/subscriptions", yt.url());
await yt.close();
check("self-check: no problem reported on intact pages", JSON.stringify((await getStore()).health || {}) === "{}", JSON.stringify((await getStore()).health));

// ---- 13. YouTube: 1 h of watch time a day, then all of YouTube is locked ------------------
{
  await setStore({ settings: { maxMinutes: 60, maxPosts: 1000 }, ytState: null, health: {} });
  const yw = await ctx.newPage();
  await yw.goto("https://www.youtube.com/watch?v=1");
  await yw.waitForTimeout(1500);
  const timer = () => yw.evaluate(() => {
    const t = document.getElementById("yfl-timer");
    return t && { text: t.textContent, inMasthead: !!t.closest("#masthead #start"), idle: t.classList.contains("yfl-idle"), line: !!document.getElementById("yfl-line")?.checkVisibility() };
  });
  let tm = await timer();
  check("YT budget: timer next to the logo shows 60 min", tm?.text === "Noch 1 h" && tm.inMasthead && tm.line, JSON.stringify(tm));
  check("YT budget: timer dimmed while nothing plays", tm?.idle === true);
  await yw.waitForTimeout(3000);
  check("YT budget: no time counted while no video plays", !((await getStore()).ytState?.usedMs > 0), JSON.stringify((await getStore()).ytState));
  check("YT budget: main video plays (test setup)", (await yw.evaluate(() => window.playVideo("#main-video"))) === true);
  await yw.waitForTimeout(8000);
  const used = (await getStore()).ytState?.usedMs || 0;
  tm = await timer();
  check("YT budget: playing video counts", used >= 4000 && used <= 9000, `${used}ms in 8s`);
  check("YT budget: timer counts down and is bright while playing", /^Noch 59:5\d$/.test(tm?.text) && !tm.idle, JSON.stringify(tm));
  check("YT budget: top line shows time used", await yw.evaluate(() => parseFloat(document.querySelector("#yfl-line > span").style.width) > 0));
  await yw.screenshot({ path: path.join(outDir, "9-youtube-timer.png") });
  await yw.evaluate(() => document.getElementById("main-video").pause());
  await yw.waitForTimeout(1500);
  const u0 = (await getStore()).ytState.usedMs;
  await yw.waitForTimeout(3000);
  check("YT budget: paused video doesn't count", (await getStore()).ytState.usedMs === u0, `${u0} -> ${(await getStore()).ytState.usedMs}`);

  await yw.goto("https://www.youtube.com/");
  await yw.waitForTimeout(1200);
  const u1 = (await getStore()).ytState.usedMs;
  check("YT budget: hover preview plays (test setup)", (await yw.evaluate(() => window.playVideo("#preview-video"))) === true);
  await yw.waitForTimeout(4000);
  check("YT budget: hover previews on thumbnails don't count", (await getStore()).ytState.usedMs === u1);

  const pop = await ctx.newPage();
  await pop.goto(`chrome-extension://${extId}/options.html`);
  await pop.waitForTimeout(600);
  check("YT budget: popup shows YouTube time left", /^(1 h|60 min|59 min)$/.test(await pop.textContent("#ytTimer")) && (await pop.textContent("#yt h1")) === "YouTube heute", await pop.textContent("#ytTimer"));
  await pop.close();

  // Nearly used up: 2 s left.
  await setStore({ settings: { maxMinutes: 60, maxPosts: 500, ytMaxMinutes: 1 }, ytState: { day: await today(), usedMs: 58000 } });
  await yw.goto("https://www.youtube.com/watch?v=2");
  await yw.waitForTimeout(1200);
  check("YT budget: timer turns red in the last 5 minutes", await yw.evaluate(() => document.getElementById("yfl-timer").classList.contains("yfl-low")));
  await yw.evaluate(() => window.playVideo("#main-video"));
  const blocked = await waitFor(() => yw.evaluate(() => document.documentElement.classList.contains("yfl-blocked")), 10000);
  const b = await yw.evaluate(() => ({
    app: document.querySelector("ytd-app").checkVisibility(),
    card: document.getElementById("yfl-block")?.checkVisibility(),
    text: document.getElementById("yfl-block")?.textContent,
    paused: document.getElementById("main-video").paused,
    timer: !!document.getElementById("yfl-timer"),
  }));
  check("YT budget: used up → YouTube locked, video stopped", blocked && !b.app && b.card && b.paused && !b.timer, JSON.stringify(b));
  check("YT budget: lock notice text", /^YouTube für heute gesperrt\./.test(b.text || "") && /Mitternacht/.test(b.text), b.text);
  await yw.screenshot({ path: path.join(outDir, "9b-youtube-locked.png") });
  await yw.evaluate(() => document.getElementById("main-video").play().catch(() => {}));
  await yw.waitForTimeout(800);
  check("YT budget: a video started while locked is stopped again", await yw.evaluate(() => document.getElementById("main-video").paused));
  for (const url of ["https://www.youtube.com/results?search_query=x", "https://www.youtube.com/feed/subscriptions", "https://www.youtube.com/@somechannel"]) {
    await yw.goto(url);
    await yw.waitForTimeout(1000);
    check(`YT budget: locked everywhere (${new URL(url).pathname})`, await yw.evaluate(() => !document.querySelector("ytd-app").checkVisibility() && document.getElementById("yfl-block")?.checkVisibility()));
  }
  check("YT budget: toolbar tooltip mentions YouTube", /YouTube: heute aufgebraucht/.test(await sw.evaluate(() => chrome.action.getTitle({}))));
  // Raising the limit only counts from tomorrow (like LinkedIn): via the popup form.
  const pop2 = await ctx.newPage();
  await pop2.goto(`chrome-extension://${extId}/options.html`);
  await pop2.waitForTimeout(600);
  await pop2.click("summary");
  await pop2.fill("#ytMaxMinutes", "90");
  await pop2.click(".save");
  await pop2.waitForTimeout(600);
  check("YT budget: raising today doesn't unlock", (await pop2.textContent("#ytTimer")) === "Gesperrt bis Mitternacht" && /ab morgen/.test(await pop2.textContent("#msg")), `${await pop2.textContent("#ytTimer")} | ${await pop2.textContent("#msg")}`);
  await pop2.close();
  await yw.waitForTimeout(800);
  check("YT budget: page stays locked after raising", await yw.evaluate(() => document.documentElement.classList.contains("yfl-blocked")));
  // Next day: free again.
  await setStore({ ytState: { day: "2000-01-01", usedMs: 999999 } });
  await yw.waitForTimeout(1500);
  check("YT budget: a new day unlocks YouTube", await yw.evaluate(() => !document.documentElement.classList.contains("yfl-blocked") && document.querySelector("ytd-app").checkVisibility()));
  await yw.close();
  await setStore({ settings: { maxMinutes: 60, maxPosts: 1000 }, ytState: null });
}

// ---- 10. Live update: a changed content.js reaches an open tab without any reload ----------
await setStore({ settings: { maxMinutes: 60, maxPosts: 1000 }, state: { day: await today(), usedMs: 0, posts: 0, seen: [] }, paused: false });
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(350, 350);
await page.waitForTimeout(1500);
const cjs = path.join(extDir, "content.js");
writeFileSync(cjs, readFileSync(cjs, "utf8").replace('const text = LFL.t("barText"', 'const text = "(neu) " + LFL.t("barText"'));
const tUpd = Date.now();
const updated = await waitFor(async () => {
  await page.mouse.move(350 + Math.random() * 20, 350);
  return /\(neu\)/.test((await status()).badge || "");
}, 20000);
s = await status();
check("changed content.js shows up in the open tab", updated, `${((Date.now() - tUpd) / 1000).toFixed(1)}s, ${s.badge}`);
check("old copy stepped aside (one counter only)", s.badges === 1, `badges=${s.badges}`);
const u0 = (await getStore()).state.usedMs;
for (let i = 0; i < 8; i++) { await page.mouse.move(300 + i * 7, 310); await page.waitForTimeout(500); }
const u1 = (await getStore()).state.usedMs;
check("time counted once, not twice, after the update", u1 - u0 >= 2000 && u1 - u0 <= 6000, `+${u1 - u0}ms in 4s`);
await page.goto("https://www.linkedin.com/jobs/");
await page.goto("https://www.linkedin.com/feed/");
await page.mouse.move(360, 360);
await page.waitForTimeout(1500);
check("new page loads get the new content.js too", /\(neu\)/.test((await status()).badge || ""));

// ---- 12. Robustness: LinkedIn and YouTube rename their elements ---------------------------
// Every element name the CSS relies on is changed. The protections must still hold (generic
// fallbacks) and the problem must be reported (popup + "!" on the toolbar icon).
const swapAll = (str, pairs) => pairs.reduce((acc, [a, b]) => acc.split(a).join(b), str);
liBody = swapAll(mock, [["componentkey", "data-k"], ["mainFeed", "feedV2"]]);
await setStore({ settings: { maxMinutes: 0.05, maxPosts: 1000, checkAfterSeconds: 2 }, state: { day: await today(), usedMs: 0, posts: 0, seen: [] }, paused: false, health: {} });
await page.goto("https://www.linkedin.com/feed/");
await waitFor(async () => {
  await page.mouse.move(300 + Math.random() * 80, 320);
  return (await status()).card;
}, 15000);
await page.waitForTimeout(1200);
const liBroken = await page.evaluate(() => ({
  nofeed: document.documentElement.classList.contains("lfl-nofeed"),
  mainHidden: [...document.querySelector("main").children].every((c) => getComputedStyle(c).visibility === "hidden"),
  cardFloating: document.getElementById("lfl-lock")?.classList.contains("lfl-floating"),
  cardVisible: document.getElementById("lfl-lock")?.checkVisibility(),
}));
check("LinkedIn renamed: locked feed page hidden completely (fail closed)", liBroken.nofeed && liBroken.mainHidden && liBroken.cardFloating && liBroken.cardVisible, JSON.stringify(liBroken));
check("LinkedIn renamed: problem reported", !!(await getStore()).health?.["linkedin-feed"]);
check("LinkedIn renamed: toolbar icon shows '!'", (await sw.evaluate(() => chrome.action.getBadgeText({}))) === "zu!", await sw.evaluate(() => chrome.action.getBadgeText({})));
const pop2 = await ctx.newPage();
await pop2.goto(`chrome-extension://${extId}/options.html`);
await pop2.waitForTimeout(500);
check("LinkedIn renamed: popup explains the problem", (await pop2.isVisible("#health")) && /Feed-Liste/.test(await pop2.textContent("#health")));
await pop2.close();
liBody = mock;
await setStore({ settings: { maxMinutes: 60, maxPosts: 1000, checkAfterSeconds: 2 }, state: { day: await today(), usedMs: 0, posts: 0, seen: [] } });
await page.bringToFront();
await page.goto("https://www.linkedin.com/feed/");
const cleared = await waitFor(async () => {
  await page.mouse.move(310 + Math.random() * 20, 330);
  return !(await getStore()).health?.["linkedin-feed"];
}, 10000);
check("LinkedIn fixed again: problem clears by itself", cleared, JSON.stringify({ health: (await getStore()).health, status: await status() }));

ytBody = swapAll(ytMock, [
  ['page-subtype="home"', 'page-subtype="start"'],
  ["ytm-shorts-lockup-view-model", "ytm-shorts-tile"],
  ["is-shorts", "data-kind"],
  ["ytd-rich-item-renderer", "ytd-rich-tile"],
  ["ytd-rich-section-renderer", "ytd-rich-group"],
  ["ytd-rich-shelf-renderer", "ytd-rich-row"],
  ["ytd-reel-shelf-renderer", "ytd-reel-row"],
  ["ytd-shelf-renderer", "ytd-row"],
  ["ytd-video-renderer", "ytd-video-tile"],
  ["grid-shelf-view-model", "grid-row"],
  ["yt-lockup-view-model", "yt-lockup-tile"],
  ["ytd-watch-next-secondary-results-renderer", "ytd-next-list"],
  ['id="sections"', 'id="sections-v2"'],
  ["ytd-comment-thread-renderer", "ytd-comment-tile"],
]);
const yb = await ctx.newPage();
const ybVis = (sel) => yb.evaluate((q) => [...document.querySelectorAll(q)].filter((e) => e.checkVisibility()).length, sel);
await yb.goto("https://www.youtube.com/");
await yb.waitForURL("**/feed/subscriptions", { timeout: 9000 }).catch(() => {});
check("YouTube renamed: home feed leak sends you to the subscriptions", new URL(yb.url()).pathname === "/feed/subscriptions", yb.url());
await yb.waitForTimeout(800);
check("YouTube renamed: Shorts in subscriptions still hidden, videos stay", (await ybVis('a[href^="/shorts/"]')) === 0 && (await ybVis(".vid")) === 2);
await yb.goto("https://www.youtube.com/results?search_query=x");
await yb.waitForTimeout(1200);
check("YouTube renamed: Shorts in search still hidden", (await ybVis('a[href^="/shorts/"]')) === 0 && (await ybVis("#r-video")) === 1);
await yb.goto("https://www.youtube.com/watch?v=1");
await yb.waitForTimeout(5000);
const sug = await yb.evaluate(() => [...document.querySelectorAll("#related .sug")].filter((e) => e.checkVisibility()).map((e) => e.dataset.id).join(","));
check("YouTube renamed: still exactly 5 suggestions", sug === "s1,s2,s3,s4,s5", sug);
const cmts = await yb.evaluate(() => ({
  shown: [...document.querySelectorAll(".cmt")].filter((e) => e.checkVisibility()).length,
  more: document.getElementById("cmt-more").checkVisibility(),
}));
check("YouTube renamed: still 30 comments, no loading more", cmts.shown === 30 && !cmts.more, JSON.stringify(cmts));
const h = (await getStore()).health || {};
check("YouTube renamed: problems reported", !!h["youtube-home"] && !!h["youtube-shorts"] && !!h["youtube-comments"], Object.keys(h).join(","));
check("YouTube renamed: toolbar icon shows '!'", (await sw.evaluate(() => chrome.action.getBadgeText({}))).endsWith("!"));
await yb.close();
ytBody = ytMock;

await ctx.close();
rmSync(extDir, { recursive: true, force: true });
rmSync(userDir, { recursive: true, force: true });
console.log(failures ? `\n${failures} FAILED` : "\nALL PASSED");
process.exit(failures ? 1 : 0);
