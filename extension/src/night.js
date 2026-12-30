/* global LFL */
// Momban's Nachtruhe in the browser: while Momban's night runs (from the lock until the Nachtruhe's end,
// also after an early unlock and after the screen is freed for agents), all of YouTube and the LinkedIn
// feed show only a calm notice and every video is paused. The service worker learns the night from Momban (native messaging) and
// stores it as `momban.night`; without Momban (store install) this script does nothing.
// Injected first on both sites; the newest copy owns the page.
(() => {
  const ME = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  document.documentElement.dataset.cfwOwner = ME;
  const alive = () => {
    try {
      return document.documentElement.dataset.cfwOwner === ME && !!chrome.runtime?.id;
    } catch {
      return false;
    }
  };
  let night = null;
  let nachtruhe = null; // "21:45-06:00"
  const yt = location.hostname.includes("youtube");
  const site = yt ? "YouTube" : "LinkedIn";
  // LinkedIn: only the feed closes at night; messages, profiles, jobs and search stay open
  // (agents use them at night). YouTube closes entirely.
  const blocks = () => yt || /^\/(feed\/?)?$/.test(location.pathname);

  // The ring around the words: how much of the night is over (Views.swift, LockView).
  function ring() {
    const NS = "http://www.w3.org/2000/svg";
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("viewBox", "0 0 460 460");
    svg.setAttribute("aria-hidden", "true");
    // Gold at the top, amber at the foot; the picture lies on its side (night.css), so right is up. Colours: night.css.
    const sun = document.createElementNS(NS, "linearGradient");
    for (const [k, v] of Object.entries({ id: "cfw-sun", x1: 1, x2: 0 })) sun.setAttribute(k, v);
    sun.append(document.createElementNS(NS, "stop"), document.createElementNS(NS, "stop"));
    sun.lastChild.setAttribute("offset", 1);
    svg.append(sun);
    for (const _ of "to") {
      const c = document.createElementNS(NS, "circle");
      for (const [k, v] of Object.entries({ cx: 230, cy: 230, r: 228, pathLength: 100 })) c.setAttribute(k, v);
      svg.append(c);
    }
    return svg;
  }
  // The night began at the Nachtruhe's start; locked by hand before that, the arc waits at 0.
  function over() {
    const [start, end] = (nachtruhe || "").split("-").map((t) => t.split(":").reduce((h, m) => h * 60 + +m, 0));
    const until = Date.parse(night.until);
    if (!until || !Number.isFinite(end - start)) return 0;
    const length = (((end - start + 1440) % 1440) || 1440) * 60000;
    return Math.min(1, Math.max(0, 1 - (until - Date.now()) / length));
  }

  function card() {
    let c = document.getElementById("cfw-night");
    if (!c) {
      c = Object.assign(document.createElement("section"), { id: "cfw-night" });
      c.setAttribute("role", "status");
      const words = document.createElement("div");
      words.append(
        Object.assign(document.createElement("h2"), { textContent: LFL.t("nightTitle") }),
        Object.assign(document.createElement("p"), { textContent: LFL.t("nightText", site, night.until_hm || "") })
      );
      c.append(ring(), words);
    }
    const arc = c.querySelector("circle + circle");
    const dash = `${(over() * 100).toFixed(2)} 200`;
    if (arc && arc.getAttribute("stroke-dasharray") !== dash) arc.setAttribute("stroke-dasharray", dash);
    if (document.body && c.parentElement !== document.body) document.body.append(c);
  }

  function render() {
    if (!alive()) {
      clearInterval(timer);
      try {
        if (!chrome.runtime?.id) throw 0;
      } catch {
        document.documentElement.classList.remove("cfw-nightmode");
        document.getElementById("cfw-night")?.remove();
      }
      return;
    }
    const on = LFL.nightActive(night) && blocks();
    document.documentElement.classList.toggle("cfw-nightmode", on);
    if (!on) {
      document.getElementById("cfw-night")?.remove();
      return;
    }
    card();
    for (const v of document.querySelectorAll("video, audio")) if (!v.paused) v.pause();
  }

  document.addEventListener(
    "play",
    (e) => {
      if (alive() && LFL.nightActive(night) && blocks() && e.target instanceof HTMLMediaElement) e.target.pause();
    },
    true
  );
  chrome.storage.onChanged.addListener((changes, area) => {
    if (area !== "local" || !alive()) return;
    if (changes.momban) {
      night = changes.momban.newValue?.night || null;
      nachtruhe = changes.momban.newValue?.nachtruhe;
      document.getElementById("cfw-night")?.remove(); // "until" may have changed
    }
    // Language: the page script (content.js / youtube.js) switches LFL's language in its own listener
    // and must see the change itself, so this script never calls setLang here; it rebuilds the card
    // after the other listeners ran.
    if (changes.settings) document.getElementById("cfw-night")?.remove();
    setTimeout(render, 0);
  });
  let timer = null;
  chrome.storage.local
    .get(["momban", "curfew", "settings"])
    .catch(() => ({}))
    .then((data) => {
      const { momban, settings } = LFL.withApp(data);
      night = momban?.night || null;
      nachtruhe = momban?.nachtruhe;
      LFL.setLang(settings?.lang);
      timer = setInterval(render, 1000); // also ends the night on time without a message
      render();
    });
})();
