# Working on Momban

Momban puts a Mac to bed: a slow shutdown, then a lock screen, while agents keep
running. README.md says what it does, docs/plan.md what comes next,
docs/design.md how it looks and speaks, extension/CLAUDE.md how the Chrome half works.

## Never

- **Nothing personal in this repository; it is public, and so is its history.** No real
  names, addresses, home folders or usage data, not in tests, screenshots or commit
  messages either. The check runs before a push: `git config core.hooksPath .githooks`.
- No telemetry, no cloud, no account.
- No command, flag or file format that lets someone out of a running night. Stricter
  applies at once, looser after 24 hours. A test covers every new setting's direction.
- A broken lock must never trap anyone: the 2 minutes after a login stay.
- Never move the folder Chrome loads (`extension/build`): its id comes from the path. So a
  checkout Chrome loads from keeps its folder name, even if that is still `curfew`.

## Where things are

| | |
|---|---|
| `Sources/Core` | rules, times, storage, the browser's messages; no UI, all tested |
| `Sources/CLI` | the `momban` command, also Chrome's native messaging host |
| `Sources/App` | menu bar, pill, dimming, lock screen (AppKit + SwiftUI) |
| `extension/` | the Chrome extension for LinkedIn and YouTube |
| `docs/design-system/tokens.json` | every colour, size and time of the look; `scripts/tokens.py` makes `Sources/App/Tokens.swift` from it |
| `scripts/migrate.sh`, `Sources/Core/OldName.swift` | the way from curfew, the name until 2026-12-29; `Tests/migration.sh` tries it in throwaway homes |
| `scripts/` | build, install, merge gate, pictures of every state (`screens.py`) |

## Try it

```sh
scripts/build.sh        # builds everything and runs the tests; needs only swiftc
scripts/merge-gate.sh   # all checks, before a merge
```

See the app on a hidden display, never on the user's: "Stage test" in README.md.

The stage runs without the kiosk options and, unless you pass `--grace <seconds>`, without the
grace after a login. Two bugs hid there until the first real evening (2026-12-28): the grace
began with the first lock instead of the app's start, and hiding the dock made macOS report a
changed screen, so the lock rebuilt itself about ten times a second. After a change to windows
or the lock, count `shield_up` in `events.ndjson` after a real lock: it must be 1 per display change.

A test with its own home folder needs `CFFIXED_USER_HOME` next to `HOME`: Swift ignores `HOME`
and would work on the real data. `MOMBAN_DIR` is enough for the command alone.

## Changes

One branch for one thing a user would notice. Rebase on `main`, run
`scripts/merge-gate.sh`, then hand over. Research goes to `docs/research/` with date,
question, result and sources.
