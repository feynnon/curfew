/* global LFL */
// curfew's Nachtruhe in the browser: while curfew's night runs (from the screen lock until its end,
// also in the free time after an early unlock), all of LinkedIn and YouTube shows only a calm notice
// and every video is paused. The service worker learns the night from curfew (native messaging) and
// stores it as `curfew.night`; without curfew (store install) this script does nothing.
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
  const site = location.hostname.includes("youtube") ? "YouTube" : "LinkedIn";

  function card() {
    let c = document.getElementById("cfw-night");
    if (!c) {
      c = Object.assign(document.createElement("section"), { id: "cfw-night" });
      c.setAttribute("role", "status");
      c.append(
        Object.assign(document.createElement("h2"), { textContent: LFL.t("nightTitle") }),
        Object.assign(document.createElement("p"), { textContent: LFL.t("nightText", site, night.until_hm || "") })
      );
    }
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
    const on = LFL.nightActive(night);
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
      if (alive() && LFL.nightActive(night) && e.target instanceof HTMLMediaElement) e.target.pause();
    },
    true
  );
  chrome.storage.onChanged.addListener((changes, area) => {
    if (area !== "local" || !alive()) return;
    if (changes.curfew) {
      night = changes.curfew.newValue?.night || null;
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
    .get(["curfew", "settings"])
    .catch(() => ({}))
    .then(({ curfew, settings } = {}) => {
      night = curfew?.night || null;
      LFL.setLang(settings?.lang);
      timer = setInterval(render, 1000); // also ends the night on time without a message
      render();
    });
})();
