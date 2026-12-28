# Cold Turkey Blocker: how it blocks, and how people get around it

- **Date:** 2026-12-25
- **Task:** Before building curfew (our own replacement), find out how Cold Turkey 4.9 Pro for macOS enforces its blocks and why the "Frozen Turkey" block the authorin set for 22:00 on 2026-12-23 never fired.
- **Method:** Read-only look at the install on the author's Mac (bundle, entitlements, LaunchAgent, decoded settings from a copy of the DB, strings in the binary). The unpacked 4.9 installer, the vendor docs and changelog, HN, AlternativeTo, Trustpilot and GitHub. Reddit refused automated access, so it is not a source here.
- **May be outdated:** after the next major Cold Turkey release (5.x).

## Why the 22:00 block didn't fire (the author's Mac)

- The enforcer is `Cold Turkey Blocker -agent`. It runs as the user's own account, from the LaunchAgent `/Library/LaunchAgents/com.getcoldturkey.blocker.agent.plist` (label `launchkeep.cold-turkey`, `KeepAlive`), and has been up since 22.11. It keeps its settings in memory and writes them back to `data-app.db`.
- On 25.12. the copy of the DB says `"Frozen Turkey": {"enabled": "false", …}`. Its schedule now has only 22:00–24:00, for Sun–Thu and Sat. The edit from 23.12. (enabled, every day 22–24 plus 0–6) is gone: the agent overwrote it with its in-memory state. So editing the DB from outside does nothing while the agent runs. The supported way in is its own CLI (`-start "Block" -random-text N`, `-add-device-block`, `-status`, `-list-blocks`).
- Consequence for curfew: Cold Turkey has no active night lock right now, so two locks won't run at once. It would only become active again if someone switched it on in the Cold Turkey UI. `curfew doctor` should check for that.

## How Cold Turkey enforces (macOS 4.9)

| Area | Mechanism | Strength |
|---|---|---|
| Process | Per-user LaunchAgent with `KeepAlive`. No root daemon, no system extension, no Network/Endpoint Security extension. Its only entitlement is an app group. | Weak: kill it in a loop from Terminal and it stays down. |
| Settings | SQLite in `/Library/Application Support/Cold Turkey/`. The folder is `chmod 777`. The value is obfuscated (`CTB17` + hex, each byte +0x11). | Weak: any user can rewrite it, and there is a public GitHub script for that. |
| Frozen Turkey | Lock screen through private `SACLockScreenImmediate` (login.framework). Sign-out through `launchctl bootout gui/<uid>`. Shut down. It re-triggers after login because the agent starts at login. | Medium: it is the real macOS login screen, and the password opens it. Cold Turkey re-locks right away. |
| Websites | Browser extensions plus native-messaging hosts (`NMHChrome/Edge/Firefox`, Safari appex). It reads browser prefs to check the extension is on and allowed in incognito. It writes Managed Preferences (`ExtensionInstallForcelist`, `IncognitoModeAvailability`). It closes a browser whose extension is off after a grace period (60 s), and closes unsupported browsers (a long hard-coded bundle-id list). | Medium: cat and mouse with every new browser. There is no network-level filter. |
| Apps | Watches running apps (NSWorkspace) and kills them by bundle or path. | OK |
| Clock | Closes System Settings when the Date & Time pane opens. No NTP/trusted time. | Weak: `sudo systemsetup -setdatetime` / `date` in Terminal are not covered. |
| Task manager | Closes Activity Monitor and Chrome's task manager. | Weak: Terminal `kill` is not covered. |
| Settings panes | Closes Login Items, Users & Groups and Screen Time while a block runs. | OK |
| Uninstall | The installer refuses to run if the `installer-locked` file exists. The in-app uninstaller fails while locked. The reinstall page makes you wait 70 s. | Weak: a single marker file. |
| Restart | Agent starts at login. A `ctjustrestarted` marker drives the "restart" lock. Since 4.2 it also covers new users. Since 4.9.1, waking from sleep counts as a login. | OK |

**Locks:** timer, random text (1–999 characters; random words since 4.5; the author's "400 words" setting is `randomTextLength: "400,words,show,keep,"`), time range, restart, password (Pro), delay (4.6). **Breaks:** pomodoro, allowance (counts only with mouse activity), random-text break, delay break, "pause for a cause". **Stats:** local only, can be exported as JSON. **CLI:** `-start/-stop/-lock/-random-text/-add-block/-add-device-block/-status/-list-blocks`.

## Bypasses people report, and the fix

| Bypass | Status |
|---|---|
| Kill the agent from Terminal in a loop | Open. Possible because it is a user process. |
| Edit the DB, disable the blocks, killall | Open since 4.5 (777 folder). 4.7 added unnamed "anti-tampering". |
| Change the time in Terminal | Open (no trusted time). |
| Safe Mode (Windows), deleting the folder | Reported. |
| Disable the Safari extension and keep Safari in the background | 4.9.2 added "block inactive tabs". |
| Cancel the installer mid-run | Fixed in 3.5. |
| Firefox safe mode, Brave Tor, guest/incognito, new Chrome Web Store, `chrome://` | Fixed in 3.7 to 4.9.1. |
| A browser it doesn't know | Ongoing list maintenance. |
| Use an admin account / a second user | Advice: work as a standard user and give the admin password away. Blocks cover new users since 4.2. |

**Other complaints:** blocks arrive late on Mac; Chrome closes although the extension is installed; sleep and midnight schedule bugs (changelog 4.7–4.9.2); the extension sees all sites; Safari 17+ needs Full Disk Access; the UI is a jQuery web view.

## What curfew takes from this

1. Enforce from a **root LaunchDaemon** with root-owned state. Settings change only through the daemon's API, never through a writable file.
2. A **one-way ratchet**: making things stricter works at once; loosening only takes effect after the block has ended. This covers agents too.
3. **Trusted time:** a monotonic clock plus the last time persisted plus an NTP/HTTPS `Date` check. If the clock jumps backwards, the block stays on.
4. The lock covers **every display and every user session** and comes back after kill, sleep or restart. The daemon restarts the lock UI, and as a last resort uses `SACLockScreenImmediate` or a logout.
5. Websites later and at **network level** (pf/DNS first, extensions only for path-level rules). Don't play catch-up with a browser list.
6. Honest limit: an admin with `sudo` can always remove a root daemon. For this goal (a hurdle, later a hard block), a fullscreen lock that also hides Terminal is enough. A truly unbypassable setup needs a standard user account or a time-locked admin password.

## Sources

- Vendor: <https://getcoldturkey.com/support/user-guide/>, <https://getcoldturkey.com/news/>, <https://getcoldturkey.com/pricing/>, <https://getcoldturkey.com/support/reinstall-instructions/>, <https://getcoldturkey.com/support/extensions/mac/safari/full-disk-access/>, installer <https://getcoldturkey.com/files/Cold_Turkey_Mac_Installer.pkg>
- Homebrew cask: <https://github.com/Homebrew/homebrew-cask/blob/master/Casks/c/cold-turkey-blocker.rb>
- Bypasses: <https://github.com/arv-anshul/ColdTurkeyBlocker-Disable>, <https://alternativeto.net/software/cold-turkey/about>, <https://news.ycombinator.com/item?id=49540394>, <https://news.ycombinator.com/item?id=49540848>, <https://www.trustpilot.com/review/getcoldturkey.com?page=2>, <https://feedcutter.xyz/guides/unbypassable-website-blocker/>
- Local: `/Applications/Cold Turkey Blocker.app` 4.9 (Info.plist, `codesign -d --entitlements`, `strings`), a copy of `data-app.db` decoded read-only on 2026-12-25.
