/* global LFL */
// Service worker: toolbar badge, injecting the LinkedIn feed limit and the YouTube filter, live updates.
// No network except reading this extension's own files. No tracking.
importScripts("i18n.js", "shared.js");

// Per site: files injected into its pages. Chrome reads them fresh from disk on every injection,
// so a change to them goes live without reloading the extension.
const SITES = [
  { host: "www.linkedin.com", match: "https://www.linkedin.com/*", js: ["font.js", "i18n.js", "shared.js", "night.js", "content.js"], css: ["night.css", "content.css"] },
  { host: "www.youtube.com", match: "https://www.youtube.com/*", js: ["font.js", "i18n.js", "shared.js", "night.js", "youtube.js"], css: ["night.css", "youtube.css"] },
];
const LIVE_FILES = [...new Set(SITES.flatMap((s) => [...s.js, ...s.css]))];
const readCss = async (site) => (await Promise.all(site.css.map(readOwn))).join("\n");
// Files only a full extension reload picks up.
const CORE = ["manifest.json", "background.js", "shared.js", "i18n.js", "_locales/de/messages.json", "_locales/en/messages.json"];
// Chrome adds update_url to the manifest of every Web Store install; an unpacked (dev) install has none.
// Only the dev install polls its own files: a store package never changes on disk, it updates via the store.
const DEV = !("update_url" in chrome.runtime.getManifest());
const POLL_MINUTES = DEV ? 0.1 : 1; // 6 s in dev (unpacked may poll faster than the 30 s minimum); store: badge only

// What the app last said was stored as `curfew`, its name until 2026-12-29: take it over once, above all a
// running night, which must hold even if the app doesn't answer.
const moved = (async () => {
  const { momban, curfew } = await chrome.storage.local.get(["momban", "curfew"]);
  if (!curfew) return;
  if (!momban) await chrome.storage.local.set({ momban: curfew });
  await chrome.storage.local.remove("curfew");
})().catch(() => {});

// ---- badge -------------------------------------------------------------------------------
// One look for every state; the word on it says which (docs/design.md: no colours).
const BADGE = { ground: "#3a3a3a", text: "#ededed" };
async function updateBadge() {
  await moved;
  const data = await chrome.storage.local.get(["settings", "state", "paused", "health", "ytState", "momban"]);
  LFL.setLang(data.settings?.lang);
  if (LFL.nightActive(data.momban?.night)) {
    await chrome.action.setBadgeText({ text: LFL.t("badgeNight") });
    await chrome.action.setBadgeBackgroundColor({ color: BADGE.ground });
    if (chrome.action.setBadgeTextColor) await chrome.action.setBadgeTextColor({ color: BADGE.text });
    await chrome.action.setTitle({ title: LFL.t("tipNight", data.momban.night.until_hm || "") });
    return;
  }
  const s = LFL.summary(data);
  const mins = Math.ceil(s.leftMs / 60000);
  const problems = Object.values(data.health || {}).map((p) => p.msg);
  // "!" = a site changed and a protection only works via its fallback or not at all (details in the popup).
  const text = { open: String(mins), paused: LFL.t("badgeOff"), done: LFL.t("badgeDone") }[s.mode] + (problems.length ? "!" : "");
  const title =
    s.mode === "done"
      ? LFL.t("tipDone")
      : LFL.t("tipOpen", LFL.fmt(s.leftMs), s.leftPosts) + (s.mode === "paused" ? LFL.t("tipPaused") : "");
  const y = LFL.ytSummary(data);
  const ytLine = y.mode === "done" ? LFL.t("tipYtDone") : LFL.t("tipYt", LFL.fmt(y.leftMs));
  const fullTitle = title + "\n" + ytLine + (problems.length ? "\n\n" + LFL.t("tipProblem") + problems.join("\n") : "");
  await chrome.action.setBadgeText({ text });
  await chrome.action.setBadgeBackgroundColor({ color: BADGE.ground });
  if (chrome.action.setBadgeTextColor) await chrome.action.setBadgeTextColor({ color: BADGE.text });
  await chrome.action.setTitle({ title: fullTitle });
}

// ---- reading own files -------------------------------------------------------------------
const readOwn = async (f) => (await fetch(chrome.runtime.getURL(f), { cache: "no-store" })).text();
async function hashOf(files) {
  const text = (await Promise.all(files.map(readOwn))).join("\u0000");
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// ---- injection ---------------------------------------------------------------------------
async function injectInto(tabId, site, css, oldCss) {
  try {
    if (oldCss && oldCss !== css) await chrome.scripting.removeCSS({ target: { tabId }, css: oldCss }).catch(() => {});
    await chrome.scripting.insertCSS({ target: { tabId }, css });
    await chrome.scripting.executeScript({ target: { tabId }, files: site.js, injectImmediately: true });
  } catch (e) {
    // Tab closed, error page or a different site by now: nothing to do.
  }
}

// liveCss was a plain string (LinkedIn only) before 0.3.
const cssBySite = (v) => (typeof v === "string" ? { "www.linkedin.com": v } : v || {});

async function injectAllTabs(oldCssBySite = {}) {
  const liveCss = {};
  for (const site of SITES) {
    const css = (liveCss[site.host] = await readCss(site));
    const tabs = await chrome.tabs.query({ url: site.match });
    await Promise.all(tabs.map((t) => injectInto(t.id, site, css, oldCssBySite[site.host])));
  }
  await chrome.storage.local.set({ liveCss, liveHash: await hashOf(LIVE_FILES) });
}

// Every real page load (not SPA route changes; the injected scripts handle those).
chrome.webNavigation.onCommitted.addListener(
  async (d) => {
    if (d.frameId !== 0) return;
    const site = SITES.find((s) => new URL(d.url).hostname === s.host);
    if (site) injectInto(d.tabId, site, await readCss(site));
  },
  { url: SITES.map((s) => ({ hostEquals: s.host })) }
);

// ---- live updates ------------------------------------------------------------------------
async function markLoaded() {
  await chrome.storage.local.set({ coreHash: await hashOf(CORE) });
}

async function checkForUpdates() {
  const { coreHash, liveHash, liveCss } = await chrome.storage.local.get(["coreHash", "liveHash", "liveCss"]);
  const diskCore = await hashOf(CORE).catch(() => null);
  if (!diskCore) return; // mid-copy or unreadable: try again next poll
  if (coreHash && diskCore !== coreHash) {
    // Manifest or service worker changed: Chrome must reload the extension from disk.
    try {
      JSON.parse(await readOwn("manifest.json")); // never reload into a half-written manifest
    } catch {
      return;
    }
    await chrome.storage.local.set({ lastReload: { at: Date.now(), from: coreHash, to: diskCore } });
    chrome.runtime.reload();
    return;
  }
  if (!coreHash) await markLoaded();
  const diskLive = await hashOf(LIVE_FILES).catch(() => null);
  if (diskLive && diskLive !== liveHash) await injectAllTabs(cssBySite(liveCss));
}

function ensureAlarm() {
  chrome.alarms.get("tick", (a) => {
    if (!a || a.periodInMinutes !== POLL_MINUTES) chrome.alarms.create("tick", { periodInMinutes: POLL_MINUTES });
  });
}

chrome.alarms.onAlarm.addListener(async (a) => {
  if (a.name !== "tick") return;
  await updateBadge(); // also rolls the badge over at midnight
  await syncMomban(false);
  if (DEV) await checkForUpdates();
});

// ---- Momban (native app) --------------------------------------------------------------------
// Momban owns the limits (one rule for everything: lowering applies now, raising after 24 h) and the
// Nachtruhe. We report today's usage and get back limits and whether the night runs. Without Momban
// (e.g. a store install) sendNativeMessage fails and the extension works on its own as before.
const HOST = "org.momban.host";
// An app from before the rename answers under its old name only. This code reaches Chrome before the new app does.
const OLD_HOST = "org.curfew.host";
const SYNC_MS = 30000;
let lastSync = 0;

async function askMomban(msg) {
  return await chrome.runtime.sendNativeMessage(HOST, msg).catch(() => chrome.runtime.sendNativeMessage(OLD_HOST, msg));
}

async function applyMombanReply(r) {
  if (!r || !r.ok) return;
  const { settings = {}, momban: old } = await chrome.storage.local.get(["settings", "momban"]);
  const momban = { connected: true, at: Date.now(), night: r.night || null, limits: r.limits || {}, pending: r.pending || [], nachtruhe: r.nachtruhe };
  const updates = { momban };
  const next = { ...settings };
  let changed = false;
  for (const k of ["maxMinutes", "maxPosts", "ytMaxMinutes"]) {
    const v = r.limits?.[k];
    if (Number.isFinite(v) && next[k] !== v) {
      next[k] = v;
      changed = true;
    }
  }
  // Momban applies its own ratchet; the extension's "stricter of old and new today" no longer applies.
  for (const k of ["prevMaxMinutes", "prevMaxPosts", "prevYtMaxMinutes", "changedDay"]) {
    if (k in next) {
      delete next[k];
      changed = true;
    }
  }
  // Momban speaks German; a fresh install connected to it starts in German (the popup can switch).
  if (!("lang" in next)) {
    next.lang = "de";
    changed = true;
  }
  if (changed) updates.settings = next;
  // Today's usage never goes down: after a reset of this extension's storage (reinstall, new id)
  // Momban gives back what was already used today.
  const u = r.usage;
  if (u && u.day === LFL.today()) {
    const got = await chrome.storage.local.get(["state", "ytState"]);
    const yt = LFL.normYt(got.ytState);
    if (u.youtubeUsedMs > yt.usedMs) updates.ytState = { ...yt, usedMs: u.youtubeUsedMs };
    const li = LFL.normState(got.state);
    if (u.linkedinUsedMs > li.usedMs || u.linkedinPosts > li.posts) {
      updates.state = { ...li, usedMs: Math.max(li.usedMs, u.linkedinUsedMs), posts: Math.max(li.posts, u.linkedinPosts) };
    }
  }
  const same = old && JSON.stringify({ ...old, at: 0 }) === JSON.stringify({ ...momban, at: 0 });
  if (!same || changed || !old || updates.ytState || updates.state || Date.now() - old.at > 60000) await chrome.storage.local.set(updates);
}

async function syncMomban(force) {
  if (!force && Date.now() - lastSync < SYNC_MS) return;
  lastSync = Date.now();
  await moved;
  const d = await chrome.storage.local.get(["settings", "state", "paused", "ytState", "health"]);
  const li = LFL.normState(d.state);
  const yt = LFL.normYt(d.ytState);
  const msg = {
    type: "sync",
    version: chrome.runtime.getManifest().version,
    day: LFL.today(),
    limits: LFL.effectiveLimits(d.settings),
    youtube: { usedMs: Math.round(yt.usedMs) },
    linkedin: { usedMs: Math.round(li.usedMs), posts: li.posts, paused: !!d.paused },
    problems: Object.values(d.health || {}).map((p) => p.msg),
  };
  try {
    await applyMombanReply(await askMomban(msg));
  } catch {
    const { momban } = await chrome.storage.local.get("momban");
    // Keep a running night until its end (fail closed); otherwise mark as not connected.
    if (momban?.connected) await chrome.storage.local.set({ momban: { ...momban, connected: false } });
  }
}

// The popup changes limits through Momban.
chrome.runtime.onMessage.addListener((m, sender, reply) => {
  if (!m || !m.mombanSet) return;
  (async () => {
    try {
      const r = await askMomban({ type: "set", field: m.mombanSet.field, value: m.mombanSet.value });
      await applyMombanReply(r);
      reply(r?.set || { result: "invalid" });
    } catch (e) {
      reply({ result: "error", message: String(e?.message || e) });
    }
  })();
  return true;
});

// ---- self-check reports from the page scripts (see LFL.reportHealth) -----------------------
let healthQueue = Promise.resolve();
chrome.runtime.onMessage.addListener((m, sender, reply) => {
  if (!m || !m.health) return;
  const { id, msg } = m.health;
  healthQueue = healthQueue
    .then(async () => {
      const { health = {} } = await chrome.storage.local.get("health");
      if (msg ? health[id]?.msg === msg : !health[id]) return;
      if (msg) health[id] = { msg, at: Date.now() };
      else delete health[id];
      await chrome.storage.local.set({ health });
    })
    .catch(() => {})
    .then(() => reply(true));
  return true; // reply comes asynchronously
});

chrome.storage.onChanged.addListener((changes, area) => {
  if (area === "local" && (changes.state || changes.settings || changes.paused || changes.health || changes.ytState || changes.momban)) updateBadge();
});

// Install, update and every reload (also the self-reload above).
chrome.runtime.onInstalled.addListener(async () => {
  const { settings } = await chrome.storage.local.get("settings");
  if (!settings) await chrome.storage.local.set({ settings: { ...LFL.DEFAULTS } });
  // Installs from before 0.4 were German-only: keep them German even if Chrome runs in English.
  else if (!("lang" in settings)) await chrome.storage.local.set({ settings: { ...settings, lang: "de" } });
  await markLoaded();
  const { liveCss } = await chrome.storage.local.get("liveCss");
  await injectAllTabs(cssBySite(liveCss)); // pick up LinkedIn/YouTube tabs that were already open
  ensureAlarm();
  updateBadge();
});

// Browser start: Chrome has just loaded the extension from disk.
chrome.runtime.onStartup.addListener(async () => {
  await markLoaded();
  ensureAlarm();
  updateBadge();
});

ensureAlarm();
updateBadge();
syncMomban(true);
