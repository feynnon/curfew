// Shared helpers for service worker, content script and popup. Everything stays in chrome.storage.local.
/* exported LFL */
var LFL = (() => {
  const DEFAULTS = { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 60 };

  const pad = (n) => String(n).padStart(2, "0");
  // Local calendar day, so the budget resets at local midnight.
  const today = () => {
    const d = new Date();
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  };

  const freshState = () => ({ day: today(), usedMs: 0, posts: 0, seen: [] });

  const normState = (s) => (s && s.day === today() ? s : freshState());

  // Settings: raising a limit only takes effect tomorrow; lowering is immediate.
  // Stored shape: { maxMinutes, maxPosts, ytMaxMinutes, prevMaxMinutes, prevMaxPosts, prevYtMaxMinutes, changedDay }
  const effectiveLimits = (s) => {
    const cur = { ...DEFAULTS, ...(s || {}) };
    if (cur.changedDay === today()) {
      return {
        maxMinutes: Math.min(cur.maxMinutes, cur.prevMaxMinutes ?? cur.maxMinutes),
        maxPosts: Math.min(cur.maxPosts, cur.prevMaxPosts ?? cur.maxPosts),
        ytMaxMinutes: Math.min(cur.ytMaxMinutes, cur.prevYtMaxMinutes ?? cur.ytMaxMinutes),
      };
    }
    return { maxMinutes: cur.maxMinutes, maxPosts: cur.maxPosts, ytMaxMinutes: cur.ytMaxMinutes };
  };

  // The settings after the user asks for new limits: today the stricter of old and new applies, tomorrow the new ones.
  const changeLimits = (s, { maxMinutes, maxPosts, ytMaxMinutes }) => {
    const now = effectiveLimits(s);
    return {
      ...s, // keep other settings (language)
      maxMinutes,
      maxPosts,
      ytMaxMinutes,
      prevMaxMinutes: now.maxMinutes,
      prevMaxPosts: now.maxPosts,
      prevYtMaxMinutes: now.ytMaxMinutes,
      changedDay: today(),
    };
  };

  const isExhausted = (state, limits) =>
    state.usedMs >= limits.maxMinutes * 60000 || state.posts >= limits.maxPosts;

  // One summary for badge, popup and in-page counter.
  // mode: "open" (budget left, feed on), "paused" (the user locked it), "done" (budget used up).
  const summary = ({ settings, state, paused }) => {
    const st = normState(state);
    const l = effectiveLimits(settings);
    const leftMs = Math.max(0, l.maxMinutes * 60000 - st.usedMs);
    const leftPosts = Math.max(0, l.maxPosts - st.posts);
    const mode = isExhausted(st, l) ? "done" : paused ? "paused" : "open";
    return { mode, leftMs, leftPosts, limits: l };
  };

  // YouTube: watch time per day (only while a video actually plays), then all of YouTube is locked
  // until midnight. Stored as ytState: { day, usedMs }. mode: "open" | "done".
  const normYt = (s) => (s && s.day === today() ? s : { day: today(), usedMs: 0 });
  const ytSummary = ({ settings, ytState }) => {
    const st = normYt(ytState);
    const limitMs = effectiveLimits(settings).ytMaxMinutes * 60000;
    const leftMs = Math.max(0, limitMs - st.usedMs);
    return { mode: leftMs > 0 ? "open" : "done", leftMs, limitMs, usedMs: st.usedMs };
  };

  // Durations as in the app (Core.swift, durationParts): always with a unit, never a colon, which only
  // means a time of day. Whole minutes, seconds only in the last 5.
  const parts = (ms) => {
    const s = Math.max(0, Math.ceil(ms / 1000));
    const m = Math.ceil(s / 60);
    if (m >= 60) return [[Math.floor(m / 60), "h"], ...(m % 60 ? [[m % 60, "min"]] : [])];
    if (s < 60) return [[s, "s"]];
    if (s > 300) return [[m, "min"]];
    return [[Math.floor(s / 60), "min"], [pad(s % 60), "s"]];
  };
  const fmt = (ms) => parts(ms).map((p) => p.join(" ")).join(" ");

  // Self-check: the page scripts report when a site changed so much that a protection no longer
  // takes hold the normal way (id -> message; null = fine). Popup and toolbar icon show open problems
  // until the same check passes again. The service worker does the writing (one queue, no lost
  // updates between tabs); see writeHealth in background.js. Stored as health: { id: { msg, at } }.
  const healthSeen = {};
  const reportHealth = async (id, problem) => {
    const msg = problem || null;
    if (healthSeen[id] === msg) return;
    healthSeen[id] = msg;
    try {
      await chrome.runtime.sendMessage({ health: { id, msg } });
    } catch {
      healthSeen[id] = undefined; // extension reloading: try again next time
    }
  };

  // UI text (i18n.js). settings.lang "de"/"en" wins; unset = the browser's language, English if not German.
  let lang = null;
  const browserLang = () => {
    try {
      return chrome.i18n.getUILanguage();
    } catch {
      return navigator.language || "en";
    }
  };
  const setLang = (v) => {
    lang = v === "de" || v === "en" ? v : browserLang().toLowerCase().startsWith("de") ? "de" : "en";
    return lang;
  };
  const getLang = () => lang || setLang(null);
  const t = (key, ...subs) => {
    const msgs = (typeof LFL_MSG !== "undefined" && LFL_MSG[getLang()]) || {};
    return (msgs[key] ?? key).replace(/\$(\d)/g, (m, i) => String(subs[i - 1] ?? m));
  };

  // Momban (native app) connection, stored by the service worker as `momban`:
  // { connected, at, night: { active, until, until_hm }, limits, pending: [{ field, value, effective_at }] }.
  // The night ends at `until` even if Momban can't be asked again (fails open only without Momban).
  const nightActive = (n) => !!(n && n.active && (!n.until || Date.parse(n.until) > Date.now()));
  // Until 2026-12-29 the app was called curfew and the key too. Pages read it under both names, because
  // they can run a moment before the service worker has moved it.
  const withApp = ({ curfew, ...data } = {}) => ({ ...data, momban: data.momban ?? curfew });
  const mombanConnected = (c) => !!(c && c.connected && Date.now() - c.at < 5 * 60000);

  return { DEFAULTS, nightActive, withApp, mombanConnected, today, freshState, normState, effectiveLimits, changeLimits, isExhausted, summary, normYt, ytSummary, parts, fmt, reportHealth, t, setLang, getLang };
})();
