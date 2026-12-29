# Momban: overview (draft, 2026-12-25)

> 2026-12-28: v0.1 is built as a native Swift app with a user-level LaunchAgent: slow shutdown from 21:15, lock at 21:45, +5 minutes once, ratchet with a 24 h delay. See README.md. The root daemon below is the next step.

Momban is a lightweight replacement for Cold Turkey Blocker. It has a CLI, it is built for agents, and the first case is the author's bedtime: the screen locks at 22:00, getting out means typing a long text, and later there may be a hard lock from 22:15.

## Architecture

```
Momban (CLI, also `momban mcp`)
        │ JSON over a Unix socket /var/run/momban.sock (peer uid via getpeereid)
        ▼
momband: root LaunchDaemon /Library/LaunchDaemons/org.momban.daemon.plist
        • policy: blocks, schedules, the ratchet ("stricter now, looser after the block ends")
        • trusted time: monotonic clock + last seen time + NTP/HTTPS Date check
        • state: /Library/Application Support/momban/ (root:wheel, 0600), append-only event log
        • watches its own plist and binary, puts them back if they are deleted
        │ XPC/socket heartbeat every 1 s
        ▼
momban-lock: per-session LaunchAgent (every GUI user, KeepAlive)
        • fullscreen window over every display (shielding window level)
        • presentation options: no app switching, no Force Quit, no Dock or menu bar
        • typing challenge: the daemon makes the text and checks every word. The lock UI only displays.
        • no heartbeat for 3 s: the daemon falls back to the macOS lock screen or a logout
momban-menu: status item in the menu bar (status, blocks, "lock now")
```

- **Agents:** `momban … --json` gives stable JSON and exit codes (0 ok, 2 usage, 3 `locked_by_design`), and `momban events --follow` streams NDJSON. `momban mcp` is the same API as an MCP server over stdio. Agents may read, add blocks and tighten them. They may not unlock or loosen anything: no such command exists over the socket. Unlocking happens only by hand, on the lock screen.
- **Lightweight:** one Rust binary for daemon and CLI, a few MB, idle at ~0 % CPU (it sleeps until the next schedule edge), no web view in the lock screen.

## Language: Rust (recommendation)

- Portable: the daemon, policy, time and CLI logic is the same code on macOS, Linux and Windows. Only the lock UI and service setup differ per platform (launchd / systemd / Windows service).
- Efficient like C, with no GC, and memory-safe. That matters for a root daemon.
- Mature libraries: `objc2-app-kit` for the native macOS window and menu bar, `tokio`, `serde`, `clap`, and an MCP SDK. Zig has no 1.0 yet and fewer system bindings, and it would be a new toolchain on this Mac. Rust is already set up for Sokki (sccache, build-slot).

## UI: as little as possible (2026-12-25)
Momban is driven through the CLI and agents (and MCP). The only UI left:
- **Lock screen:** it has to exist, because that is the product.
- **Menu-bar popover (dial):** status, today's blocks, „Jetzt sperren“. It is read-only, apart from that one button.
- **Notifications:** 10 minutes before a block, at its start, at the end of an early unlock.

There is no settings window. Blocks, rules, strict mode and history go through `momban …` or an agent. The look is in `docs/design-system/` (Eclipse).

## Version 1 (the first case)

- One block "Nachtruhe": daily 22:00 to 06:00, the whole screen, every display, every user.
- Unlock: type 400 random German words (a typo means that word doesn't count, and paste is disabled). That gives 30 minutes free, then the lock returns.
- Optional hard mode from 22:15: no way out until 06:00.
- Holds up against: killing the lock, a restart, sleep, a second user, changing the clock, deleting the plist or binary, and agents.
- CLI: `status`, `ls`, `block add/tighten`, `log`, `events`, `doctor`, `mcp`. Menu bar with status and the timeline.
- `momban doctor` also checks Cold Turkey for an overlapping block.

## Later

Websites (pf/DNS, later browser extensions for paths), apps (kill by bundle id), breaks and allowances, statistics and the 14-night view, "your own words" as the typing text, a settings window, Linux (systemd + a Wayland lock) and Windows (service + secure desktop), signing and notarization, and a Homebrew tap.

## Testing without locking the real screen

1. **Core logic** (schedule, ratchet, typing check, clock jumps): unit tests with a fake clock. That covers most of it, with no UI.
2. **Daemon and CLI:** integration tests with `--root <tmpdir>` and a user socket. No root needed, and nothing touches the real screen.
3. **Lock UI:** on backstage's hidden virtual display. A `--test-display <id>` flag covers only the stage, with no presentation options, and `backstage shot` takes screenshots. Typed text goes to the lock process via CGEvent to its pid.
4. **Full end-to-end** (root daemon, restart, clock change, kill): in a macOS VM (Tart/Apple Virtualization). Otherwise, as a night run on the real Mac.
