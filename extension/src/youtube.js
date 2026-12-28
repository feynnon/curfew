/* global LFL */
// YouTube: the parts CSS can't do. Notice on the home page, Shorts filter chip, /shorts/ links,
// the 5 suggestions next to a video, the first 30 comments, theater mode by default, and the daily
// watch budget (1 h of playing video, then all of YouTube is locked until midnight).
// Injected by the service worker like the LinkedIn script; the newest copy owns the page.
//
// Robustness: youtube.css hides things by YouTube's element names, which change every year or two.
// This script therefore also works from what never changes (URLs like /watch?v= and /shorts/, and
// "a card is the largest box around exactly one video link"), and it checks the result: if Shorts
// or recommendations show up anyway, it hides them by that generic route and reports the problem
// (popup + "!" on the toolbar icon), so a broken selector is noticed instead of silently leaking.
(() => {
  const ME = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  document.documentElement.dataset.yflOwner = ME;
  const alive = () => {
    try {
      return document.documentElement.dataset.yflOwner === ME && !!chrome.runtime?.id;
    } catch {
      return false;
    }
  };
  const report = (id, problem) => LFL.reportHealth(id, problem);
  const shown = (el) => el.checkVisibility() && el.getClientRects().length > 0;

  // A page counts as settled 4 s after it (or its URL) appeared; checks only run on settled pages.
  let pageKey = location.href;
  let pageSince = Date.now();
  const settled = () => Date.now() - pageSince > 4000;

  // ---- generic helpers (no YouTube element names) --------------------------------------------
  const videoKey = (a) => {
    const href = a.getAttribute("href") || "";
    if (href.startsWith("/shorts/")) return href.split(/[?#]/)[0];
    try {
      return "v:" + new URL(href, location.origin).searchParams.get("v");
    } catch {
      return href;
    }
  };
  const MEDIA = 'a[href^="/watch"], a[href^="/shorts/"]';
  // The card of a video link: climb while the parent still holds links to this one video only.
  function cardOf(a, stop) {
    const key = videoKey(a);
    let el = a;
    while (el.parentElement && el.parentElement !== stop && el.parentElement !== document.body) {
      const p = el.parentElement;
      if ([...p.querySelectorAll(MEDIA)].some((x) => videoKey(x) !== key)) break;
      el = p;
    }
    return el;
  }
  // Links in text (description, comments) are not cards; menus, notifications and the mini player
  // are not the page.
  const inText = (a) =>
    !!a.closest(
      "#comments, #description, ytd-text-inline-expander, yt-attributed-string, #yfl-home, " +
        "ytd-miniplayer, ytd-popup-container, tp-yt-iron-dropdown, [role=dialog], [role=menu], [role=listbox], #masthead, #guide, tp-yt-app-drawer"
    );
  const setClass = (el, cls, on) => {
    if (el.classList.contains(cls) !== on) el.classList.toggle(cls, on);
  };

  // ---- home ----------------------------------------------------------------------------------
  function homeNotice() {
    const browse = document.querySelector('ytd-browse[page-subtype="home"]');
    if (!browse || browse.querySelector("#yfl-home")) return;
    const n = document.createElement("div");
    n.id = "yfl-home";
    const h = document.createElement("h2");
    h.textContent = LFL.t("ytHomeTitle");
    const p = document.createElement("p");
    const a = document.createElement("a");
    a.href = "/feed/subscriptions";
    a.textContent = LFL.t("ytHomeLink");
    p.append(LFL.t("ytHomeBefore"), a, LFL.t("ytHomeAfter"));
    n.append(h, p);
    browse.prepend(n);
  }

  // Check: on the home page no video may be visible. If one is, the CSS no longer matches:
  // go to the subscriptions instead (works whatever YouTube calls its elements).
  function checkHome() {
    if (location.pathname !== "/" || !settled()) return;
    const leak = [...document.querySelectorAll(MEDIA)].some((a) => !inText(a) && shown(a));
    report("youtube-home", leak ? LFL.t("healthYtHome") : null);
    if (leak) location.replace("/feed/subscriptions");
  }

  // ---- Shorts --------------------------------------------------------------------------------
  function hideShortsChips() {
    for (const chip of document.querySelectorAll("yt-chip-cloud-chip-renderer, chip-view-model, yt-chip-view-model")) {
      if (chip.textContent.trim() === "Shorts") chip.classList.add("yfl-hidden");
    }
  }

  function noShorts() {
    if (!location.pathname.startsWith("/shorts/")) return;
    for (const v of document.querySelectorAll("video")) v.pause();
    location.replace("/feed/subscriptions");
  }

  // Check: no visible link to a Short anywhere. A leaking card is hidden generically and reported.
  function catchShorts() {
    // Undo stale marks: YouTube reuses elements, a marked card may hold a normal video by now.
    for (const el of document.querySelectorAll(".yfl-fb-shorts")) {
      if (!el.querySelector('a[href^="/shorts/"]')) {
        el.classList.remove("yfl-fb-shorts", "yfl-hidden");
      }
    }
    for (const a of document.querySelectorAll('a[href^="/shorts/"]')) {
      if (inText(a) || !shown(a)) continue;
      const card = cardOf(a);
      card.classList.add("yfl-fb-shorts", "yfl-hidden");
    }
    if (settled()) {
      report("youtube-shorts", document.querySelector(".yfl-fb-shorts") ? LFL.t("healthYtShorts") : null);
    }
  }

  // ---- next to a video -------------------------------------------------------------------------
  // Keep the first 5 real videos (no Shorts, mixes or playlists), hide every other card in the list.
  // Found by links, not element names; youtube.css additionally hides the list by name before this
  // runs, so nothing flashes up. Recomputed every run: YouTube reuses these elements.
  const MAX_SUGGESTIONS = 5;
  function limitSuggestions() {
    if (location.pathname !== "/watch") return;
    const box =
      document.querySelector("ytd-watch-next-secondary-results-renderer") ||
      document.querySelector("#related") ||
      document.querySelector("#secondary");
    if (!box) return;
    const cards = new Map(); // card -> is a plain video
    for (const a of box.querySelectorAll(MEDIA)) {
      if (a.closest("ytd-playlist-panel-renderer")) continue;
      const card = cardOf(a, box);
      if (card === box) continue;
      const plain = !card.querySelector('a[href^="/shorts/"], a[href*="list="]');
      cards.set(card, (cards.get(card) ?? true) && plain);
    }
    let kept = 0;
    for (const [card, plain] of cards) {
      const keep = plain && kept < MAX_SUGGESTIONS;
      if (keep) kept++;
      setClass(card, "yfl-keep", keep);
      setClass(card, "yfl-hidden", !keep);
      card.parentElement?.setAttribute("data-yfl-list", "");
    }
    if (settled() && cards.size) {
      const visible = [...cards.keys()].filter(shown).length;
      report(
        "youtube-suggestions",
        visible > MAX_SUGGESTIONS
          ? LFL.t("healthYtTooMany", visible, MAX_SUGGESTIONS)
          : kept === 0
            ? LFL.t("healthYtNoSuggestions")
            : null
      );
    }
  }

  // ---- comments ------------------------------------------------------------------------------
  // The first 30 entries of the comment list, then nothing: the "load more" trigger is always the
  // last entry, so it is hidden with the rest once 30 are there. Replies stay as they are.
  // Real structure (2026-12-13): ytd-comments#comments > … #sections > #contents > ytd-comment-thread-renderer
  // …, ytd-continuation-item-renderer. If that changes: the descendant with the most children.
  const MAX_COMMENTS = 30;
  function commentList(root) {
    const known = root.querySelector("#sections > #contents");
    if (known) return { list: known, generic: false };
    let best = null;
    for (const el of root.querySelectorAll("*")) {
      if (el.childElementCount >= 10 && (!best || el.childElementCount > best.childElementCount)) best = el;
    }
    return { list: best, generic: !!best };
  }
  function limitComments() {
    if (location.pathname !== "/watch") return;
    const root = document.querySelector("ytd-comments") || document.querySelector("#comments");
    if (!root) return;
    const { list, generic } = commentList(root);
    const note = document.getElementById("yfl-comments-end");
    if (!list) {
      note?.remove();
      return;
    }
    const entries = [...list.children].filter((c) => c.id !== "yfl-comments-end");
    const threads = entries.filter((c) => !/continuation/i.test(c.tagName));
    entries.forEach((c, i) => setClass(c, "yfl-hidden", i >= MAX_COMMENTS));
    const full = threads.length >= MAX_COMMENTS;
    if (full) {
      const n = note || Object.assign(document.createElement("p"), { id: "yfl-comments-end" });
      n.textContent = LFL.t("ytCommentsEnd", MAX_COMMENTS);
      if (n.previousElementSibling !== list) list.after(n);
    } else note?.remove();
    if (settled() && entries.length) {
      report("youtube-comments", generic ? LFL.t("healthYtComments") : null);
    }
  }

  // ---- theater mode --------------------------------------------------------------------------
  // Once per video. If you switch it off for a video, it stays off for that video.
  let theaterFor = null;
  function theaterByDefault() {
    if (location.pathname !== "/watch") return;
    const id = new URLSearchParams(location.search).get("v");
    if (!id || id === theaterFor) return;
    const flexy = document.querySelector("ytd-watch-flexy");
    const button = document.querySelector(".ytp-size-button");
    if (!flexy || !button || flexy.getAttribute("video-id") !== id) return; // page not ready for this video yet
    theaterFor = id;
    if (!flexy.hasAttribute("theater") && !flexy.hasAttribute("fullscreen")) button.click();
  }

  // ---- daily watch budget --------------------------------------------------------------------
  // Counts only while a video really plays (paused, ended, buffering and hover previews don't count;
  // a video playing in a background tab does). Generic: any <video> element, no YouTube names needed
  // except to skip the muted hover previews on thumbnails. Then YouTube is locked until midnight:
  // everything in <body> but our notice is hidden (fail closed) and every video is paused.
  let settings = {};
  let ytState = LFL.normYt(null);
  let ready = false;
  const ysum = () => LFL.ytSummary({ settings, ytState });
  // Hover previews on thumbnails (real structure 2026-12-21: ytd-video-preview > … #inline-player).
  // Fallback if renamed: a muted video outside the main player.
  const isPreview = (v) =>
    !!v.closest("ytd-video-preview, #video-preview, #inline-preview-player, #inline-player") ||
    (v.muted && !v.closest("#movie_player"));
  const playing = () =>
    [...document.querySelectorAll("video")].some((v) => !v.paused && !v.ended && v.readyState > 2 && !isPreview(v));

  let writeChain = Promise.resolve();
  function commitYt(addMs) {
    writeChain = writeChain
      .then(async () => {
        if (!alive()) return;
        const { ytState: stored } = await chrome.storage.local.get("ytState");
        const s = LFL.normYt(stored);
        s.usedMs += addMs;
        await chrome.storage.local.set({ ytState: s });
        ytState = s;
      })
      .catch(() => {});
  }

  let lastTick = Date.now();
  let wasPlaying = false;
  let pendingMs = 0;
  function budgetTick() {
    if (!ready || !alive()) return;
    const now = Date.now();
    // Background tabs may tick late; count the gap only if the video played at both ends of it.
    const dt = Math.min(now - lastTick, 60000);
    lastTick = now;
    if (ytState.day !== LFL.today()) ytState = LFL.normYt(null); // midnight while the tab is open
    const p = playing();
    if (p && wasPlaying && ysum().mode === "open") {
      pendingMs += dt;
      ytState.usedMs += dt; // optimistic, for the timer
    }
    wasPlaying = p;
    if (pendingMs && (pendingMs >= 5000 || !p || ysum().mode !== "open")) {
      const add = pendingMs;
      pendingMs = 0;
      commitYt(add);
    }
    renderBudget();
  }

  function el(tag, attrs, children) {
    const n = Object.assign(document.createElement(tag), attrs || {});
    n.append(...(children || []));
    return n;
  }

  // Thin line across the very top of the window (time used) and a timer next to the YouTube logo.
  // If the logo area is not found once the page has settled, the timer floats at the top instead.
  function ensureTimer() {
    let line = document.getElementById("yfl-line");
    if (!line) {
      line = el("div", { id: "yfl-line" }, [el("span")]);
      line.setAttribute("aria-hidden", "true");
    }
    if (!line.isConnected) document.documentElement.append(line);
    let t = document.getElementById("yfl-timer");
    if (!t) {
      t = el("div", { id: "yfl-timer", role: "status" });
    }
    const slot = document.querySelector("ytd-masthead #start, #masthead #start");
    if (slot) {
      t.classList.remove("yfl-floating");
      if (t.parentElement !== slot) slot.append(t);
    } else if (!settled()) {
      t.remove(); // masthead still loading: don't float over the search box meanwhile
    } else if (!t.isConnected || t.parentElement !== document.documentElement) {
      t.classList.add("yfl-floating");
      document.documentElement.append(t);
    }
    return { line, t };
  }

  function blockCard() {
    let c = document.getElementById("yfl-block");
    if (!c) {
      const s = ysum();
      c = el("section", { id: "yfl-block" }, [
        el("h2", { textContent: LFL.t("ytDoneTitle") }),
        el("p", { textContent: LFL.t("ytDoneText", Math.round(s.limitMs / 60000)) }),
      ]);
      c.setAttribute("aria-label", LFL.t("ytDoneTitle"));
    }
    if (c.parentElement !== document.body && document.body) document.body.append(c);
  }

  function renderBudget() {
    if (!ready || !alive()) return;
    const s = ysum();
    const root = document.documentElement;
    const blocked = s.mode === "done";
    setClass(root, "yfl-blocked", blocked);
    if (blocked) {
      for (const v of document.querySelectorAll("video")) {
        if (!v.paused) v.pause();
      }
      document.getElementById("yfl-timer")?.remove();
      document.getElementById("yfl-line")?.remove();
      blockCard();
      return;
    }
    document.getElementById("yfl-block")?.remove();
    const { line, t } = ensureTimer();
    const text = LFL.t("ytTimer", LFL.fmt(s.leftMs));
    if (t.textContent !== text) t.textContent = text;
    t.title = LFL.t("ytTimerTip", Math.round(s.limitMs / 60000));
    setClass(t, "yfl-low", s.leftMs <= 5 * 60000);
    setClass(t, "yfl-idle", !wasPlaying);
    setClass(line, "yfl-low", s.leftMs <= 5 * 60000);
    line.firstChild.style.width = `${Math.round(Math.min(1, s.usedMs / (s.limitMs || 1)) * 1000) / 10}%`;
  }

  // A video that starts while YouTube is locked is stopped right away.
  document.addEventListener(
    "play",
    (e) => {
      if (alive() && ready && ysum().mode === "done" && e.target instanceof HTMLMediaElement) e.target.pause();
    },
    true
  );
  document.addEventListener("visibilitychange", () => {
    if (alive() && document.visibilityState !== "visible" && pendingMs) {
      const add = pendingMs;
      pendingMs = 0;
      commitYt(add);
    }
  });

  function run() {
    if (!alive()) {
      clearInterval(timer);
      clearInterval(budgetTimer);
      // Extension gone and nobody took over: leave YouTube as it was.
      try {
        if (!chrome.runtime?.id) throw 0;
      } catch {
        document.documentElement.classList.remove("yfl-blocked");
        for (const id of ["yfl-timer", "yfl-line", "yfl-block"]) document.getElementById(id)?.remove();
      }
      return;
    }
    if (location.href !== pageKey) {
      pageKey = location.href;
      pageSince = Date.now();
    }
    noShorts();
    homeNotice();
    hideShortsChips();
    catchShorts();
    limitSuggestions();
    limitComments();
    theaterByDefault();
    checkHome();
  }

  // YouTube is a SPA: react to its own navigation event and check every half second as a fallback.
  document.addEventListener("yt-navigate-start", () => alive() && noShorts());
  document.addEventListener("yt-navigate-finish", run);
  let timer = null;
  let budgetTimer = null;
  chrome.storage.onChanged.addListener((changes, area) => {
    if (area !== "local" || !alive()) return;
    if (changes.ytState) ytState = LFL.normYt(changes.ytState.newValue);
    if (changes.settings) {
      settings = changes.settings.newValue || {};
      const before = LFL.getLang();
      if (before !== LFL.setLang(settings.lang)) {
        // rebuilt in the new language
        for (const id of ["yfl-home", "yfl-comments-end", "yfl-block"]) document.getElementById(id)?.remove();
      }
      document.getElementById("yfl-block")?.remove(); // limit text may have changed
    }
    renderBudget();
  });
  chrome.storage.local
    .get(["settings", "ytState"])
    .catch(() => ({}))
    .then(({ settings: st, ytState: ys } = {}) => {
      settings = st || {};
      ytState = LFL.normYt(ys);
      LFL.setLang(settings.lang);
      ready = true;
      timer = setInterval(run, 500);
      budgetTimer = setInterval(budgetTick, 1000);
      run();
      renderBudget();
    });
})();
