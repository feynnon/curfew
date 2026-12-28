# curfew

A night lock for the Mac, driven by the CLI and agents. From 21:45 the screen goes black until 06:00; agents and everything else keep running, only you are put out. Getting out early means typing 400 words.

## The evening

| When | What you see |
|---|---|
| 21:15 | A small pill top right: „Nachtruhe in 30 min“. The countdown also sits in the menu bar. Its × hides the pill until the next reminder (10, 5 and 1 minute left). |
| 21:40 | The pill offers „+5 Minuten“, once per evening. |
| 21:44 | The screen dims over the last minute. |
| 21:45 | The dimmed screen goes black in 1.5 s: „Gute Nacht. Nachtruhe bis 06:00“ in a ring that fills over the night. Dock and menu bar hidden, app switching off. |
| any time | Start typing: 400 words, then 30 minutes free, then it locks again. |
| 23:30 | The screen is free again, for agents' night runs (`curfew set bildschirm-frei 23:30`). LinkedIn's feed and YouTube stay closed. |
| 06:00 | Everything is free again. |

## In Chrome

The extension in `extension/` (LinkedIn feed budget, 1 h of YouTube a day, no Shorts or recommendation feeds) talks to curfew:

- During the night (from the lock until 06:00, also in the 30 free minutes after typing and after 23:30) YouTube and the LinkedIn feed show only „Nachtruhe.“. LinkedIn messages, profiles and jobs stay open (agents use them).
- Its limits live in curfew, under the same ratchet: `curfew set youtube 45`, `curfew set linkedin 15`, `curfew set linkedin-beitraege 15`. Raising them in the extension's popup also waits 24 hours.
- `curfew status` shows today's YouTube and LinkedIn use; `curfew doctor` notices when Chrome runs but the extension is gone.
- Without curfew the extension works on its own (that is the Web Store version).

## Rules (the ratchet)

- Earlier or stricter: applies at once.
- Later or looser (incl. switching it off): applies after 24 hours, never in the middle of a night.
- `+5 Minuten` only in the last 5 minutes, once per evening.
- No command unlocks. Agents cannot let you out.
- After a login or restart during the night, the lock comes 2 minutes later, so a broken lock can never trap you.

## Commands

```
curfew status [--json]
curfew set nachtruhe 21:45-06:00
curfew set words 400            # also: freeMinutes, warnMinutes, extendMinutes, dimSeconds, enabled
curfew set youtube 45           # also: linkedin (feed minutes), linkedin-beitraege (feed posts)
curfew extend                   # +5 minutes
curfew lock                     # lock now, until 06:00
curfew log | doctor | config
```

Refused changes exit with code 3.

## Build and install

`scripts/build.sh` (plain swiftc, runs the tests) and `scripts/install.sh` (~/Applications/Curfew.app, ~/.local/bin/curfew, LaunchAgent `org.curfew.agent`). Data: `~/Library/Application Support/curfew/`.

Extension: `cd extension && npm install && npm test` (headless; `test/curfew.mjs` uses `build/curfew` as the native host). Commits on `main` copy `extension/src` to `extension/build`, the folder Chrome loads unpacked; it reloads itself within seconds.

Stage test: `open -n -g -a build/Curfew.app --args --test-display <id> --fake-now <ISO> --data-dir <dir>` puts every window on a backstage display, without kiosk options; `<dir>/test-keys` types into the lock screen.

## Limits

- It runs as the user: whoever wants to can stop it with `launchctl bootout`. It is a nudge, not a safe.
- The lock covers every real display but not backstage's hidden „Backstage“ display, so agents' UI tests keep working at night.
- If the lid is closed, the Mac sleeps and agents pause; that is macOS, not curfew.
