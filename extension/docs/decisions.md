# Decisions and the owner's wishes (newest last)

| Date | Wish / decision | Result |
|---|---|---|
| 11.12.2026 | Max. 20 min or 20 posts of LinkedIn feed a day, then the feed is gone; recruiter chats must keep working (Cold Turkey's 30-min block blocked them). | v0.1: feed-only limit, everything else free. Cold Turkey's LinkedIn/YouTube blocks were already disabled; left untouched (encoded DB). |
| 11.12. | Lock the feed by hand, unlock while budget is left; visible timer; never reinstall the extension. | Lock/unlock, toolbar badge, self-updating unpacked install (git hook deploy + SW polling/reload). |
| 11.12. | Lock card looked broken after locking mid-scroll. | Scroll forced to top on every render while locked; card follows LinkedIn's light/dark theme. |
| 11.12. | YouTube: hide the general feed; full feed only in search, subscriptions, channels; no Shorts. | v0.3: home notice, Shorts hidden everywhere, /shorts/ → subscriptions. |
| 12.12. | Publish in the Chrome Web Store? | Store mode (`update_url` → no live updates), package, listing, images. Waiting for the developer account. |
| 12.12. | Never noticed the small bottom-left counter; wants the button on top above the feed, sticky. | Sticky budget bar above the feed. |
| 13.12. | YouTube: sidebar next to videos back, max. 5 videos; theater mode by default. | Generic 5-card limit; theater once per video (stays off if turned off for that video). Autoplay was already off. |
| 13.12. | YouTube: only the top 30 comments ("minimise all doomscrolling"). | First 30 entries of the comment list; the load-more trigger hidden with them. |
| 13.12. | "Is this robust against YouTube/LinkedIn updates?" | Generic fallbacks by URL/position, fail-closed LinkedIn lock, self-check with `!` + popup note; test 12 renames every element in the mocks. |
| 13.12. | English store version. | v0.4: i18n de/en, language switch in popup; the dev Chrome runs in English, so that install is pinned to German. |
| 13.12. | Remove LinkedIn's right sidebar on the feed (puzzles, follow suggestions, ads). | Hidden on /feed/ only, found by position. |
| 17.12. | Own repo with docs and CLAUDE.md so a new agent can continue. | This file, `CLAUDE.md`, private GitHub repo. |
| 21.12. | YouTube: max. 1 h watch time a day, timer/bar at the top, counts only while actively watching a video; after that YouTube is blocked entirely. | v0.5: counts while a `<video>` plays (hover previews excluded; background tabs count, ads count), timer pill next to the logo + 3 px line at the top of the window, then everything on www.youtube.com hidden and videos paused until midnight. Limit in the popup, same raise-tomorrow rule. |
