# Plan

Goal: a public Mac app anyone installs with one Homebrew command, for people who
let agents work at night and want to be sent to bed themselves.

## 1. Identity (now)
- [x] Name: **Momban**, checked against apps, packages and domains (`docs/research/2026-12-28-name.md`)
- [x] Rename app, command, data folder, Chrome host and repository, with a migration
- [ ] Trademark registers looked up by hand (TMview, USPTO, DPMA)
- [x] Logo: app icon, small sizes, menu-bar mark, extension icon
- [x] Design polish of pill, menu, lock screen, Chrome notice
- [x] Typing: someone holds the door shut
- [x] Dusk: a soft, reddish light in the last five minutes before the lock; the lock itself stays black
- [x] One look for icon and app: the ring's line in the sun's colours, a notice shaped like macOS's
- [x] Design guide in `docs/design.md`

## 2. Ready for strangers
- [ ] English next to German, chosen by the system
- [ ] First start: pick your times, see the lock once, know the way out
- [ ] Neutral defaults; the screen-free hours and browser limits are off until wanted
- [ ] The app sets itself up (LaunchAgent, CLI, Chrome host) without the repository
- [ ] The extension on the Chrome Web Store, or a clear way without it
- [ ] Clean uninstall
- [ ] Tested on a fresh user account, Apple silicon and Intel, macOS 14 and later

## 3. Publish
- [ ] Signed and notarised build, GitHub release
- [ ] Homebrew cask in `feynnon/homebrew-tap`
- [ ] README with pictures, a page, a short film

## Later
- A root daemon, for a lock that can't be stopped with `launchctl` (see `overview.md`)
