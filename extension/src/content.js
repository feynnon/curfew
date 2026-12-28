/* global LFL */
// LinkedIn Feed-Limit: counts active feed time and seen posts; locks the feed when the daily budget
// is used up or when the user locks it. Injected by the service worker (fresh from disk each
// time), so a newer copy can be injected into an open tab: the newest instance owns the page and
// older ones shut themselves down.
(() => {
  const TICK_MS = 1000;
  const ME = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  document.documentElement.dataset.lflOwner = ME;
  try {
    document.documentElement.dataset.lflVersion = chrome.runtime.getManifest().version;
  } catch {}

  // Selectors: structure, test ids and ARIA first (LinkedIn's class names are hashed and change).
  const FEED_LIST_SEL = [
    '[data-testid="mainFeed"]',
    '[role="list"][componentkey*="mainFeed"]',
    ".scaffold-finite-scroll", // older UI
  ].join(",");
  const POST_SEL = [
    '[role="listitem"][componentkey^="update-card"]',
    '[data-testid="mainFeed"] > [role="listitem"]',
    '[data-id^="urn:li:activity"]', // older UI
    '[data-urn^="urn:li:activity"]',
    "div.feed-shared-update-v2",
  ].join(",");

  let settings = {};
  let paused = false;
  let state = LFL.freshState();
  let ready = false;
  let stopped = false;
  let interval = null;
  let lastActivity = 0;
  const observed = new WeakSet();
  const seen = new Set();
  let writeChain = Promise.resolve();

  // Self-check: a feed page counts as settled after 8 s (settings.checkAfterSeconds, tests only).
  let feedSince = 0;
  const feedSettled = () =>
    feedSince && Date.now() - feedSince > (settings.checkAfterSeconds || 8) * 1000 && document.visibilityState === "visible";

  // No scroll/mouse/key for 60 s = not "active". settings.idleSeconds only exists for tests.
  const idleMs = () => (settings.idleSeconds || 60) * 1000;
  const sum = () => LFL.summary({ settings, state, paused });
  const feedList = () => document.querySelector(FEED_LIST_SEL);
  const isFeed = () => {
    const p = location.pathname;
    if (/^\/feed\/?$/.test(p)) return true;
    return p === "/" && !!feedList(); // logged-in home sometimes renders the feed on "/"
  };
  const tabActive = () =>
    document.visibilityState === "visible" && document.hasFocus() && Date.now() - lastActivity < idleMs();

  // ---- lifecycle ---------------------------------------------------------------------------
  const contextAlive = () => {
    try {
      return !!chrome.runtime?.id;
    } catch {
      return false;
    }
  };
  // A newer copy took over, or the extension was reloaded/removed: get out of the way.
  function alive() {
    if (stopped) return false;
    if (document.documentElement.dataset.lflOwner === ME && contextAlive()) return true;
    stopped = true;
    clearInterval(interval);
    io.disconnect();
    if (!contextAlive() && document.documentElement.dataset.lflOwner === ME) {
      // Extension gone and nobody took over: leave LinkedIn as it was.
      document.documentElement.classList.remove("lfl-feed", "lfl-locked");
      document.getElementById("lfl-bar")?.remove();
      document.getElementById("lfl-lock")?.remove();
    }
    return false;
  }

  // ---- storage -----------------------------------------------------------------------------
  function adoptState(s) {
    state = LFL.normState(s);
    seen.clear();
    for (const id of state.seen || []) seen.add(id);
  }

  // Serialized read-modify-write so several LinkedIn tabs don't lose each other's counts.
  function commit(mutate) {
    writeChain = writeChain
      .then(async () => {
        if (!alive()) return;
        const { state: stored } = await chrome.storage.local.get("state");
        const s = LFL.normState(stored);
        mutate(s);
        if (s.seen.length > 800) s.seen = s.seen.slice(-800);
        await chrome.storage.local.set({ state: s });
        adoptState(s);
      })
      .catch(() => {});
    return writeChain;
  }

  const setPaused = (v) => chrome.storage.local.set({ paused: !!v }).catch(() => {});

  // ---- post counting -----------------------------------------------------------------------
  const anonIds = new WeakMap();
  let anonCounter = 0;
  const idFor = (el) => {
    const id = el.getAttribute("componentkey") || el.getAttribute("data-id") || el.getAttribute("data-urn");
    if (id) return id;
    if (!anonIds.has(el)) anonIds.set(el, `anon-${Date.now()}-${anonCounter++}`);
    return anonIds.get(el);
  };

  const io = new IntersectionObserver(
    (entries) => {
      if (!ready || !alive() || !isFeed() || sum().mode !== "open" || document.visibilityState !== "visible") return;
      const fresh = [];
      for (const e of entries) {
        if (!e.isIntersecting) continue;
        const h = e.boundingClientRect.height;
        if (h < 80) continue; // spacers, dividers, empty placeholders
        // "Seen" = at least half visible, or 300 px of a very tall post.
        if (e.intersectionRect.height < Math.min(300, h * 0.5)) continue;
        const id = idFor(e.target);
        if (!seen.has(id)) {
          seen.add(id);
          fresh.push(id);
        }
      }
      if (fresh.length) {
        commit((s) => {
          for (const id of fresh) {
            if (!s.seen.includes(id)) {
              s.seen.push(id);
              s.posts += 1;
            }
          }
        });
      }
    },
    { threshold: [0, 0.25, 0.5, 0.75, 1] }
  );

  function observePosts() {
    for (const el of document.querySelectorAll(POST_SEL)) {
      if (!observed.has(el)) {
        observed.add(el);
        io.observe(el);
      }
    }
  }

  // ---- UI ----------------------------------------------------------------------------------
  // Follow LinkedIn's own theme (its page background), not the OS setting: LinkedIn can be light
  // while macOS is dark.
  function pageIsDark() {
    const m = getComputedStyle(document.body || document.documentElement).backgroundColor.match(/\d+(\.\d+)?/g);
    if (!m || m.length < 3 || (m.length > 3 && Number(m[3]) === 0)) return false;
    const [r, g, b] = m.map(Number);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b < 100;
  }

  function h(tag, attrs, children) {
    const n = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs || {})) {
      if (k === "onclick") n.addEventListener("click", v);
      else n.setAttribute(k, v);
    }
    for (const c of children || []) n.append(c);
    return n;
  }

  // Budget bar: sits directly above the feed list and sticks to the top while scrolling.
  function ensureBar() {
    let b = document.getElementById("lfl-bar");
    if (!b) {
      b = h("div", { id: "lfl-bar", role: "region", "aria-label": LFL.t("actionTitle") }, [
        h("div", { class: "lfl-info" }, [
          h("span", { class: "lfl-text", role: "status" }),
          h("span", { class: "lfl-meter", "aria-hidden": "true" }, [h("span", { class: "lfl-fill" })]),
        ]),
        h("button", { type: "button", class: "lfl-pause", title: LFL.t("lockNowTitle"), onclick: () => setPaused(true) }, [
          LFL.t("barButton"),
        ]),
      ]);
    }
    const list = feedList();
    if (list && list.parentElement) {
      b.classList.remove("lfl-floating");
      if (b.nextElementSibling !== list) list.parentElement.insertBefore(b, list);
    } else if (!b.isConnected) {
      b.classList.add("lfl-floating");
      (document.body || document.documentElement).append(b);
    }
    return b;
  }

  function lockCard(s) {
    const link = (href, text) => h("a", { href }, [text]);
    const links = h("p", { class: "lfl-links" }, [
      link("/messaging/", LFL.t("linkMessages")),
      link("/jobs/", LFL.t("linkJobs")),
      link("/notifications/", LFL.t("linkNotifications")),
      link("/mynetwork/", LFL.t("linkNetwork")),
    ]);
    if (s.mode === "paused") {
      return h("section", { id: "lfl-lock", "data-mode": "paused", "aria-label": LFL.t("pausedLabel") }, [
        h("h2", {}, [LFL.t("pausedTitle")]),
        h("p", {}, [LFL.t("pausedLeft", LFL.fmt(s.leftMs), s.leftPosts)]),
        h("p", {}, [
          h("button", { type: "button", class: "lfl-unpause", onclick: () => setPaused(false) }, [LFL.t("unlock")]),
        ]),
        links,
      ]);
    }
    return h("section", { id: "lfl-lock", "data-mode": "done", "aria-label": LFL.t("doneLabel") }, [
      h("h2", {}, [LFL.t("doneTitle")]),
      h("p", {}, [LFL.t("doneText", s.limits.maxMinutes, s.limits.maxPosts)]),
      links,
    ]);
  }

  function ensureLockCard(s) {
    let card = document.getElementById("lfl-lock");
    const key = s.mode === "paused" ? `paused|${LFL.fmt(s.leftMs)}|${s.leftPosts}` : `done|${s.limits.maxMinutes}|${s.limits.maxPosts}`;
    if (card && card.dataset.key !== key) {
      card.remove();
      card = null;
    }
    const list = feedList();
    if (card && (list ? card.nextElementSibling === list : card.isConnected)) return;
    if (!card) {
      card = lockCard(s);
      card.dataset.key = key;
    }
    if (list && list.parentElement) {
      card.classList.remove("lfl-floating");
      list.parentElement.insertBefore(card, list);
    } else {
      card.classList.add("lfl-floating");
      (document.body || document.documentElement).append(card);
    }
  }

  function render() {
    if (!ready || !alive()) return;
    const root = document.documentElement;
    const onFeed = isFeed();
    const s = sum();
    const locked = onFeed && s.mode !== "open";
    root.classList.toggle("lfl-feed", onFeed);
    root.classList.toggle("lfl-locked", locked);
    root.classList.toggle("lfl-dark", pageIsDark());
    // Right-hand rail on the feed (puzzle games, "Add to your feed", ads): pure distraction, always hidden.
    // Found by position (an <aside> right of the middle), so a renamed label doesn't bring it back.
    for (const a of document.querySelectorAll("main aside")) {
      const right = onFeed && a.getBoundingClientRect().left > window.innerWidth / 2;
      if (a.classList.contains("lfl-rail") !== right) a.classList.toggle("lfl-rail", right);
    }
    // Fail closed: if LinkedIn renamed its feed list, a locked feed page hides all of main, not nothing.
    root.classList.toggle("lfl-nofeed", locked && !feedList());
    if (locked) {
      // Nothing scrolls while locked, so keep the notice in view. Checked on every render, not only
      // when locking: a lock that hits mid-scroll would otherwise be overtaken by trackpad momentum.
      const main = document.querySelector("main");
      if (main && main.scrollTop > 0) main.scrollTo(0, 0);
      if (window.scrollY > 0) window.scrollTo(0, 0);
    }

    const bar = document.getElementById("lfl-bar");
    const card = document.getElementById("lfl-lock");
    if (!onFeed) {
      bar?.remove();
      card?.remove();
      return;
    }
    if (locked) {
      bar?.remove();
      ensureLockCard(s);
      return;
    }
    card?.remove();
    const b = ensureBar();
    const text = LFL.t("barText", LFL.fmt(s.leftMs), s.leftPosts);
    const t = b.querySelector(".lfl-text");
    if (t.textContent !== text) t.textContent = text;
    // The meter shows whichever budget is closer to running out.
    const used = Math.max(
      1 - s.leftMs / (s.limits.maxMinutes * 60000 || 1),
      1 - s.leftPosts / (s.limits.maxPosts || 1)
    );
    b.querySelector(".lfl-fill").style.width = `${Math.round(Math.min(1, Math.max(0, used)) * 100)}%`;
    b.classList.toggle("lfl-idle", !tabActive());
  }

  // ---- self-check --------------------------------------------------------------------------
  // Reports (popup + "!" on the toolbar icon) when LinkedIn's markup no longer matches, so a broken
  // selector is noticed instead of silently letting the feed through.
  function checkHealth() {
    if (!feedSettled()) return;
    const list = feedList();
    LFL.reportHealth(
      "linkedin-feed",
      list ? null : LFL.t("healthLinkedInFeed")
    );
    if (!list || sum().mode !== "open") return; // a hidden list has no sizes to check
    const tall = [...list.children].filter((c) => c.getBoundingClientRect().height >= 80).length;
    const posts = list.querySelectorAll(POST_SEL).length;
    LFL.reportHealth("linkedin-posts", tall > 0 && posts === 0 ? LFL.t("healthLinkedInPosts") : null);
  }

  // ---- main loop ---------------------------------------------------------------------------
  let pendingMs = 0;
  function flush() {
    const add = pendingMs;
    if (!add) return;
    pendingMs = 0;
    commit((s) => {
      s.usedMs += add;
    });
  }

  function tick() {
    if (!ready || !alive()) return;
    if (state.day !== LFL.today()) adoptState(null); // midnight rollover while the tab is open
    feedSince = isFeed() ? feedSince || Date.now() : 0;
    checkHealth();
    if (isFeed() && sum().mode === "open") {
      observePosts();
      if (tabActive()) {
        pendingMs += TICK_MS;
        state.usedMs += TICK_MS; // optimistic local update for the counter
        if (pendingMs >= 3000 || sum().mode !== "open") flush();
      }
    }
    if (pendingMs && (!tabActive() || !isFeed() || sum().mode !== "open")) flush(); // don't lose seconds before a pause
    render(); // also catches SPA navigation (history API), checked every second
  }

  const markActive = () => {
    lastActivity = Date.now();
  };
  for (const ev of ["scroll", "wheel", "keydown", "mousemove", "pointerdown", "touchmove"]) {
    window.addEventListener(ev, markActive, { capture: true, passive: true });
  }
  window.addEventListener("popstate", () => setTimeout(render, 0));
  document.addEventListener("visibilitychange", () => {
    if (!alive()) return;
    if (document.visibilityState !== "visible") flush();
    render();
  });
  window.addEventListener("pagehide", () => alive() && flush());

  chrome.storage.onChanged.addListener((changes, area) => {
    if (area !== "local" || !alive()) return;
    if (changes.settings) {
      settings = changes.settings.newValue || {};
      if (LFL.getLang() !== LFL.setLang(settings.lang)) {
        // Language switched in the popup: rebuild the texts.
        document.getElementById("lfl-bar")?.remove();
        document.getElementById("lfl-lock")?.remove();
      }
    }
    if (changes.paused) paused = !!changes.paused.newValue;
    if (changes.state) adoptState(changes.state.newValue);
    if (changes.paused && !paused) markActive();
    render();
  });

  chrome.storage.local.get(["settings", "state", "paused"]).then(({ settings: st, state: s, paused: p }) => {
    settings = st || {};
    LFL.setLang(settings.lang);
    paused = !!p;
    adoptState(s);
    ready = true;
    if (document.hasFocus()) markActive();
    render();
    interval = setInterval(tick, TICK_MS);
  });
})();
