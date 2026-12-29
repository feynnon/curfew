# Momban Chrome extension (Feed-Limit: LinkedIn + YouTube): agent handbook

The browser half of Momban (moved here from the private repo feynnon/linkedin-feed-limit on 2026-12-28, as a
snapshot without its history). Paths below are relative to `extension/`. Momban's own handbook is `../README.md`.
the owner's Chrome extension against doomscrolling. Read this first, then `README.md` (features, selectors, tests) and
`docs/decisions.md` (what the owner asked for and why things are the way they are). You can continue without asking anyone.

## What it does (v0.5.0, 21.12.2026)

- **LinkedIn feed:** daily budget of 20 min active time or 20 posts, then the feed is gone until midnight. Messaging,
  jobs, profiles, search, notifications always stay free (recruiter chats!). Sticky bar above the feed with time left and
  "Feed sperren"; lock card with "Feed wieder freigeben" (only while budget is left). Right-hand rail on the feed hidden.
- **YouTube daily limit:** 60 min of playing video (`ytState`, `settings.ytMaxMinutes`), timer next to the logo and a
  line at the top; then all of www.youtube.com is locked until midnight (fail closed: `body > *` hidden, videos paused).
- **YouTube:** no home feed, no Shorts anywhere (/shorts/ redirects to subscriptions), max. 5 suggestions next to a video,
  first 30 comments only, theater mode by default. Search, subscriptions and channels show everything (the owner's wish).
- **Toolbar badge:** minutes left / `aus` / `zu`; a trailing `!` = a self-check found a site redesign (details in popup).
- **Languages:** German + English (`src/i18n.js`), switch in the popup. the owner's install is pinned to German (`settings.lang`).

## Momban connection (0.6.0, 28.12.2026)

- Native messaging host `org.momban.host` = the `momban` CLI itself (Chrome starts it with the extension origin as
  first argument; code in `../Sources/Core/Browser.swift`). Manifest written by `../scripts/install.sh` into
  `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/`.
- Until 2026-12-29 the app was called curfew. A commit on `main` reaches Chrome within seconds, the app is installed
  later, so both sides understand both names: the extension asks `org.momban.host`, then `org.curfew.host`; the old host
  file stays and its command passes on to `momban`; the stored key `curfew` is taken over once. `test/update.mjs` tries
  every order with the old extension from git. The prefix `cfw-` stays: it is only seen inside a page, and during an
  update old and new script must find the same notice.
- `background.js` `syncMomban()` every 30 s: reports today's usage, gets limits, pending changes and the night.
  Stored as `momban` in `chrome.storage.local`. Momban owns the limits (`youtubeMinutes`, `linkedinMinutes`,
  `linkedinPosts` in its config, same ratchet as the Nachtruhe: lower now, higher after 24 h); on first contact
  it adopts the extension's values. The popup changes limits through Momban when connected.
- `night.js`/`night.css`: during Momban's night (lock until end, also after an early unlock) all of LinkedIn and
  YouTube shows only a notice; videos paused. Holds until `night.until` even if Momban stops answering.
- Without Momban (store install) everything works as before, on its own.
- Momban keeps today's usage (`browser.json`) and gives it back if the extension's storage was reset (reinstall,
  new id): usage only grows within a day. A fresh install connected to Momban starts in German.
- Lesson (28.12.): Chrome resolves symlinks when it loads an unpacked extension, so pointing the old folder at a new
  one gives a *new* id with empty storage. Never move the folder Chrome loads; the id comes from its real path.
- Tests: `test/momban.mjs` and `test/update.mjs` run the real `../build/momban` as host (run `../scripts/build.sh` first).

## Map

| Path | What |
|---|---|
| `src/` | The extension source. **Edit only here.** |
| `src/background.js` | Service worker: badge, injects the page scripts itself (no `content_scripts`), live updates, health queue |
| `src/content.js` + `content.css` | LinkedIn feed limit, bar, lock card, rail, self-check |
| `src/youtube.js` + `youtube.css` | YouTube filters; generic fallbacks by URL (`/watch?v=`, `/shorts/`), self-check |
| `src/shared.js` | Budget logic (`LFL.summary`), i18n `LFL.t`, `LFL.reportHealth` |
| `src/i18n.js`, `src/_locales/` | UI texts (de/en); `_locales` only for manifest name/description |
| `src/options.html/js` | Popup = options page (timer, lock toggle, budget, language) |
| `build/` | **Generated, gitignored.** What the dev Chrome loads unpacked (id `fcijpdfopbihfjjebaflnipeeiiphfih`, derived from this path; the old feed-limit install had `ogepebbaakcpehflgmmcbkobehdfkhjp`). Never edit. |
| `scripts/deploy.sh` | src/ of HEAD → build/ (run by Momban's git hooks `../.githooks` on `main`) |
| `scripts/package.sh` | Chrome Web Store zip → `dist/` |
| `scripts/store-assets.mjs` | Store screenshots → `store/de`, `store/en` |
| `store/` | Store listing texts (`LISTING.md`), privacy policy, images |
| `test/e2e.mjs`, `test/store.mjs` | Headless Playwright tests against local mock pages (`test/mock-*.html`) |

## How changes reach the owner (no clicks, no reinstall)

the owner's Chrome (Profile 2) runs the **unpacked** extension from `build/` (id `fcijpdfopbihfjjebaflnipeeiiphfih`,
developer mode on). Commit on `main` → `.githooks/post-commit` runs `scripts/deploy.sh` → within ~6 s the service worker
notices: page-script/CSS changes are re-injected into open tabs; changes to `CORE` files (manifest, background, shared,
i18n, _locales) trigger `chrome.runtime.reload()`. New host permissions are granted without a click for unpacked installs.
After cloning Momban: `git config core.hooksPath .githooks`, then in `extension/`: `npm install`, `npx playwright install chromium`, `sh scripts/deploy.sh`.

## Workflow

1. Change `src/`. If you add a protection, add a self-check (`LFL.reportHealth`) and a generic fallback, see README
   "Wenn LinkedIn oder YouTube umbauen".
2. `npm test` (e2e in German + store/English). Add checks for what you built; mocks mirror the real DOM.
3. Commit on `main` (deploys). Push (`origin` = github.com/feynnon/momban, **public**: no personal data in code or docs).
4. Verify on the real sites with Claude in Chrome: **new tab only, close it afterwards**, never the owner's tabs.
   Pause/mute videos via JS. LinkedIn feed checks cost the owner a few seconds/posts of budget; say so. Read the extension's
   storage without UI: `strings ".../Chrome/Profile 2/Local Extension Settings/<id>/000003.log" | grep health`.
5. Handover per `~/.claude/CLAUDE.md` (TLDR with status word, Next, the owner's to-dos).

## Rules

- Never copy Chrome cookies into Playwright; tests use mocks, real checks use Claude in Chrome.
- Fail closed: if a selector breaks, hide more rather than let the feed through, and report it (`!`).
- Selectors: date the real-DOM check in comments (e.g. "Real structure (2026-12-13)").
- the owner's UI stays German; store default is English.
- Store version detection: Chrome adds `update_url` to store installs → `DEV=false`, no live updates.

## Open

- **Chrome Web Store:** package, texts and images ready (`store/`, `dist/`). Waiting for the owner: developer account
  (one-time US$5, https://chrome.google.com/webstore/devconsole) and "öffentlich" vs. "nicht gelistet". Then upload via
  Claude in Chrome; submitting needs his explicit OK. Bump `version` in `src/manifest.json` for every store upload.
- Optional ideas the owner hasn't asked for: limits for YouTube subscriptions/search, a weekly real-site canary.
