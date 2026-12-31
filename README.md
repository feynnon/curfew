# Momban

A night lock for the Mac, driven by the CLI and agents. From 21:45 the screen goes black until 06:00; agents and everything else keep running, only you are put out. Getting out early means typing 40 words.

## The evening

| When | What you see |
|---|---|
| 21:15 | A notice top right: „Nachtruhe in 30 min“. The countdown also sits in the menu bar. Its × hides the notice until the next reminder (10, 5 and 1 minute left). |
| 21:40 | The notice offers „+5 Minuten“, once per evening. |
| 21:40 | It gets evening on the screen: a red glow along the bottom edge, the night from the top, dark over the last minute. Clicks go through it, macOS's screenshots don't show it. |
| 21:45 | The dark screen goes black in 1.5 s: „Gute Nacht. Nachtruhe bis 06:00“ in a ring that fills over the night. Dock and menu bar hidden, app switching off. |
| any time | Start typing: 40 words, then 30 minutes free, then it locks again. |
| 23:30 | The screen is free again, for agents' night runs (`momban set bildschirm-frei 23:30`). LinkedIn's feed and YouTube stay closed. |
| 06:00 | Everything is free again. |

## In Chrome

The extension in `extension/` (LinkedIn feed budget, 1 h of YouTube a day, no Shorts or recommendation feeds) talks to Momban:

- During the night (from the lock until 06:00, also in the 30 free minutes after typing and after 23:30) YouTube and the LinkedIn feed show only „Nachtruhe.“. LinkedIn messages, profiles and jobs stay open (agents use them).
- Its limits live in Momban, under the same ratchet: `momban set youtube 45`, `momban set linkedin 15`, `momban set linkedin-beitraege 15`. Raising them in the extension's popup also waits 24 hours.
- `momban status` shows today's YouTube and LinkedIn use; `momban doctor` notices when Chrome runs but the extension is gone.
- Without Momban the extension works on its own (that is the Web Store version).

## Rules (the ratchet)

- Earlier or stricter: applies at once.
- Later or looser (incl. switching it off): applies after 24 hours, never while the screen is locked.
- Two equal times are no night. That, too, waits 24 hours.
- `+5 Minuten` only in the last 5 minutes, once per evening.
- No command unlocks. Agents cannot let you out.
- After a login or restart during the night, the lock comes 2 minutes later, so a broken lock can never trap you.

## Commands

```
momban status [--json]
momban set nachtruhe 21:45-06:00
momban set words 40             # also: freeMinutes, warnMinutes, extendMinutes, dimSeconds, enabled
momban set youtube 45           # also: linkedin (feed minutes), linkedin-beitraege (feed posts)
momban extend                   # +5 minutes
momban lock                     # lock now, until 06:00
momban log | doctor | config
```

Refused changes exit with code 3, invalid ones (such as 0 words, more than a day of minutes, or a free screen outside the night) with 2.

If a file in the data folder is damaged, only its bad values are lost, and the ones from the last save (`*.copy.json`) take their place. `momban status` and `momban doctor` say so; the damaged file stays beside the new one. A number larger than Momban allows counts as the largest one.

Typing the words frees the screen even if nothing can be saved, for example on a full disk; after a restart that is forgotten.

## Build and install

`scripts/build.sh` (plain swiftc, runs the tests) and `scripts/install.sh` (~/Applications/Momban.app, ~/.local/bin/momban, LaunchAgent `org.momban.agent`). Data: `~/Library/Application Support/momban/`.

Until 2026-12-29 the app was called curfew. `scripts/install.sh` moves such an installation along with its settings, waiting changes and usage, by day only; if the new app doesn't start, the old one comes back. `scripts/migrate.sh back` returns to the old app with today's data. `curfew …` still works and passes everything on to `momban`.

Extension: `cd extension && npm install && npm test` (headless; `test/momban.mjs` uses `build/momban` as the native host). Commits on `main` copy `extension/src` to `extension/build`, the folder Chrome loads unpacked; it reloads itself within seconds.

Stage test: `open -n -g -a build/Momban.app --args --test-display <id> --fake-now <ISO> --data-dir <dir>` puts every window on a backstage display, without kiosk options; `<dir>/test-keys` types into the lock screen. Windows on the stage never take the keyboard, so you can keep typing while a test runs.

## Limits

- It runs as the user: whoever wants to can stop it with `launchctl bootout`. It is a nudge, not a safe.
- The lock covers every real display but not backstage's hidden „Backstage“ display, so agents' UI tests keep working at night.
- If the lid is closed, the Mac sleeps and agents pause; that is macOS, not Momban.
