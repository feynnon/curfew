/* global LFL */
const $ = (id) => document.getElementById(id);
// Static texts: <… data-i18n="key"> gets the message in the chosen language.
function staticTexts() {
  document.documentElement.lang = LFL.getLang();
  for (const el of document.querySelectorAll("[data-i18n]")) el.textContent = LFL.t(el.dataset.i18n);
  document.title = LFL.t("popTitle");
}
let current = { mode: "open" };
let connected = false;

async function load() {
  const data = await chrome.storage.local.get(["settings", "state", "paused", "health", "ytState", "curfew"]);
  const lang = LFL.setLang(data.settings?.lang);
  if (document.documentElement.lang !== lang) staticTexts();
  connected = LFL.curfewConnected(data.curfew);
  const night = LFL.nightActive(data.curfew?.night);
  $("cfw").hidden = !connected && !night;
  $("cfw").classList.toggle("night", night);
  $("cfwText").textContent = night ? LFL.t("popCurfewNight", data.curfew.night.until_hm || "") : LFL.t("popCurfew", data.curfew?.nachtruhe || "");
  $("cfwPending").replaceChildren(
    ...(connected ? data.curfew.pending || [] : []).map((p) =>
      Object.assign(document.createElement("li"), {
        textContent: LFL.t("popPending", LFL.t("field" + p.field), p.value, new Date(p.effective_at).toLocaleString(lang, { weekday: "short", hour: "2-digit", minute: "2-digit" })),
      })
    )
  );
  $("note").textContent = connected ? LFL.t("popCurfewNote") : LFL.t("popNote");
  $("lang").value = data.settings?.lang || "auto";
  const problems = Object.values(data.health || {});
  $("health").hidden = !problems.length;
  $("healthList").replaceChildren(...problems.map((p) => Object.assign(document.createElement("li"), { textContent: p.msg })));
  const cur = { ...LFL.DEFAULTS, ...(data.settings || {}) };
  if (document.activeElement?.tagName !== "INPUT") {
    $("maxMinutes").value = cur.maxMinutes;
    $("maxPosts").value = cur.maxPosts;
    $("ytMaxMinutes").value = cur.ytMaxMinutes;
  }
  const y = LFL.ytSummary(data);
  $("yt").dataset.mode = y.mode;
  if (y.mode === "done") {
    $("ytTimer").textContent = LFL.t("popYtDone");
    $("ytSub").textContent = LFL.t("popYtBack");
  } else {
    $("ytTimer").replaceChildren(LFL.fmt(y.leftMs), Object.assign(document.createElement("small"), { textContent: LFL.t("popMin") }));
    $("ytSub").textContent = LFL.t("popYtSub");
  }
  const s = (current = LFL.summary(data));
  $("root").dataset.mode = s.mode;
  const toggle = $("toggle");
  if (s.mode === "done") {
    $("timer").textContent = LFL.t("popUsedUp");
    $("sub").textContent = LFL.t("popBackAtMidnight");
    toggle.textContent = LFL.t("popLockedTillMidnight");
    toggle.disabled = true;
    toggle.className = "toggle secondary";
  } else {
    $("timer").innerHTML = "";
    $("timer").append(LFL.fmt(s.leftMs), Object.assign(document.createElement("small"), { textContent: LFL.t("popMin") }));
    $("sub").textContent = LFL.t("popPostsLeft", s.leftPosts) + (s.mode === "paused" ? LFL.t("popLockedSuffix") : "");
    toggle.disabled = false;
    toggle.textContent = s.mode === "paused" ? LFL.t("unlock") : LFL.t("popLockNow");
    toggle.className = s.mode === "paused" ? "toggle" : "toggle secondary";
  }
}

$("toggle").addEventListener("click", async () => {
  if (current.mode === "done") return;
  await chrome.storage.local.set({ paused: current.mode !== "paused" });
});

$("f").addEventListener("submit", async (e) => {
  e.preventDefault();
  const { settings = {} } = await chrome.storage.local.get("settings");
  const eff = LFL.effectiveLimits(settings); // what applies right now
  const maxMinutes = Math.max(1, Math.round(Number($("maxMinutes").value)));
  const maxPosts = Math.max(1, Math.round(Number($("maxPosts").value)));
  const ytMaxMinutes = Math.max(1, Math.round(Number($("ytMaxMinutes").value)));
  if (connected) {
    // curfew decides: lowering applies now, raising after 24 h.
    const wanted = { maxMinutes, maxPosts, ytMaxMinutes };
    let msg = LFL.t("popSetApplied");
    for (const [field, value] of Object.entries(wanted)) {
      if (value === settings[field]) continue;
      const r = await chrome.runtime.sendMessage({ curfewSet: { field, value } }).catch(() => null);
      if (!r || r.result === "error" || r.result === "invalid") {
        msg = LFL.t("popSetFailed");
        break;
      }
      if (r.result === "pending") msg = LFL.t("popSetPending");
    }
    $("msg").textContent = msg;
    load();
    return;
  }
  const next = {
    maxMinutes,
    maxPosts,
    ytMaxMinutes,
    // Today the stricter of old and new applies; tomorrow the new values.
    prevMaxMinutes: eff.maxMinutes,
    prevMaxPosts: eff.maxPosts,
    prevYtMaxMinutes: eff.ytMaxMinutes,
    changedDay: LFL.today(),
  };
  await chrome.storage.local.set({ settings: { ...settings, ...next } }); // keep other settings (language)
  const raised = maxMinutes > eff.maxMinutes || maxPosts > eff.maxPosts || ytMaxMinutes > eff.ytMaxMinutes;
  $("msg").textContent = raised ? LFL.t("popSavedRaised") : LFL.t("popSaved");
  load();
});

$("lang").addEventListener("change", async () => {
  const { settings = {} } = await chrome.storage.local.get("settings");
  const v = $("lang").value;
  const next = { ...settings };
  if (v === "auto") delete next.lang;
  else next.lang = v;
  await chrome.storage.local.set({ settings: next });
});

chrome.storage.onChanged.addListener(load);
setInterval(load, 1000); // the timer ticks while the feed is open in another tab
load();
