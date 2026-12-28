# Chrome Web Store: Eintrag (Stand 13.12.2026, Version 0.4.0)

Upload: `sh scripts/package.sh` → `dist/feed-limit-<version>.zip`. Bilder: `node scripts/store-assets.mjs` → `store/de/*.png`, `store/en/*.png`.

Standardsprache des Pakets ist **Englisch** (`default_locale: en`); Deutsch kommt als zweite Sprache dazu. Im Dashboard unter
„Store-Eintrag“ zuerst Englisch ausfüllen, dann über das Sprachmenü Deutsch hinzufügen.
Die Extension zeigt sich in der Browsersprache (Deutsch, sonst Englisch); im Popup unter „Tagesbudget ändern“ umstellbar.
Dashboard: https://chrome.google.com/webstore/devconsole

## Store listing: English (default)

- **Name** (from src/_locales/en/messages.json): Feed Limit (LinkedIn + YouTube)
- **Summary** (max. 132 characters): LinkedIn: a daily feed budget, messages/jobs stay free. YouTube: no recommended feed, no Shorts, 5 suggestions, theater mode.
- **Category:** Productivity (Workflow & Planning)
- **Images:** store/en/1-daily-budget.png, store/en/2-feed-gone.png, store/en/3-youtube.png (1280×800), promo tile store/en/promo-440x280.png, icon src/icons/128.png

**Description:**

Scroll less without blocking LinkedIn or YouTube altogether.

LinkedIn
– The feed gets a daily budget: 20 minutes of active time or 20 posts, whichever comes first.
– After that the feed is gone until midnight. Messaging, profiles, jobs, search and notifications keep working – so recruiter chats stay reachable.
– A bar above the feed and a timer on the toolbar icon show what's left.
– The right-hand sidebar on the feed (games, follow suggestions, ads) is gone.
– Lock the feed yourself at any time and unlock it while budget is left. Locked time doesn't count.
– Change the budget in the popup; a higher budget only applies from tomorrow.

YouTube
– One hour of video a day (only time a video actually plays counts), with a timer at the top. Then YouTube is locked until midnight.
– No recommended feed on the home page.
– Next to a video: at most 5 suggestions, nothing loads on scroll.
– Only the first 30 comments, no endless loading.
– No Shorts, anywhere.
– Videos open in theater mode.
– Search, subscriptions and channels show everything.

Robust
– If LinkedIn or YouTube change their pages, Feed Limit falls back to safe defaults and shows a "!" on its icon instead of silently letting the feed through.

Privacy
– All data (budget, time used) stays local in your browser (chrome.storage.local).
– No account, no server, no tracking, no analytics.

Languages: English, German.

Feed Limit is an independent project and is not affiliated with LinkedIn or YouTube.

**Privacy tab (English answers):**

- **Single purpose:** Limit the feeds on LinkedIn and YouTube so you spend less time scrolling endlessly; all other features of these sites stay usable.
- **Permission justifications:**
  - `storage`: stores the daily budget and the time used, locally in the browser.
  - `alarms`: updates the toolbar timer every minute and rolls the budget over at midnight.
  - `scripting`: hides the feed and the recommendations on linkedin.com and youtube.com (the extension's own CSS and script).
  - `webNavigation`: notices when a LinkedIn or YouTube page loads, to apply the limit there right away.
  - Host permissions `https://www.linkedin.com/*`, `https://www.youtube.com/*`: the only two sites the extension changes.
- **Remote code:** No.
- **Data usage:** none of the categories; tick all three certifications.

## Store listing: Deutsch

- **Name** (aus src/_locales/de/messages.json): Feed-Limit (LinkedIn + YouTube)
- **Kurzbeschreibung** (aus src/_locales/de/messages.json, max. 132 Zeichen): LinkedIn: Feed mit Tagesbudget, Nachrichten/Jobs frei. YouTube: kein Empfehlungs-Feed, keine Shorts, nur 5 Vorschläge, Kinomodus.
- **Kategorie:** Produktivität (Workflow & Planung)
- **Sprache:** Deutsch
- **Bilder:** store/de/1-tagesbudget.png, store/de/2-feed-zu.png, store/de/3-youtube.png (1280×800), Promo-Kachel store/de/promo-440x280.png, Icon src/icons/128.png

**Beschreibung:**

Weniger scrollen, ohne LinkedIn ganz zu sperren.

LinkedIn
– Der Feed hat ein Tagesbudget: 20 Minuten aktive Zeit oder 20 Beiträge, je nachdem was zuerst kommt.
– Danach verschwindet der Feed bis Mitternacht. Nachrichten, Profile, Jobs, Suche und Benachrichtigungen funktionieren weiter – Recruiter-Chats bleiben also erreichbar.
– Ein Timer an der Toolbar zeigt die übrigen Minuten.
– Die rechte Seitenleiste im Feed (Spiele, Folge-Vorschläge, Werbung) ist weg.
– Du kannst den Feed jederzeit selbst sperren und wieder freigeben, solange noch Budget übrig ist. Gesperrte Zeit zählt nicht.
– Das Budget lässt sich ändern; ein höheres Budget gilt erst ab morgen.

YouTube
– Kein Empfehlungs-Feed auf der Startseite. Neben Videos höchstens 5 Vorschläge, ohne Nachladen.
– Nur die ersten 30 Kommentare, kein endloses Nachladen.
– Videos starten im Kinomodus.
– Keine Shorts, nirgends.
– Suche, Abos und Kanäle zeigen alles.

Datenschutz
– Alle Daten (Budget, verbrauchte Zeit) bleiben lokal in deinem Browser (chrome.storage.local).
– Kein Konto, kein Server, kein Tracking, keine Analyse.

Robust
– Bauen LinkedIn oder YouTube ihre Seiten um, greift Feed-Limit auf sichere Notfall-Regeln zurück und zeigt ein „!“ am Symbol, statt den Feed still durchzulassen.

Sprachen: Deutsch, Englisch.

Feed-Limit ist ein unabhängiges Projekt und gehört weder zu LinkedIn noch zu YouTube.

## Datenschutz-Tab (Privacy practices)

- **Single purpose:** Feeds auf LinkedIn und YouTube begrenzen, damit man weniger Zeit mit endlosem Scrollen verbringt; alle anderen Funktionen der Seiten bleiben nutzbar.
- **Begründung der Berechtigungen:**
  - `storage`: speichert Tagesbudget und verbrauchte Zeit lokal im Browser.
  - `alarms`: aktualisiert den Timer an der Toolbar jede Minute und setzt das Budget um Mitternacht zurück.
  - `scripting`: blendet den Feed bzw. die Empfehlungen auf linkedin.com und youtube.com aus (CSS und Skript der Extension).
  - `webNavigation`: erkennt das Laden einer LinkedIn- oder YouTube-Seite, um die Begrenzung dort sofort einzufügen.
  - Host-Berechtigungen `https://www.linkedin.com/*`, `https://www.youtube.com/*`: nur auf diesen beiden Seiten wird etwas verändert.
- **Remote code:** Nein. Die Extension lädt keinen Code von außen.
- **Datennutzung:** Keine der Kategorien ankreuzen (es werden keine Nutzerdaten erhoben oder übertragen). Alle drei Bestätigungen ankreuzen.
- **Datenschutzerklärung (URL):** nur nötig, wenn Daten erhoben werden; Text dafür liegt in store/PRIVACY.md.

## Vertrieb (Distribution)

- **Sichtbarkeit:** „Nicht gelistet“ (nur per Link installierbar) oder „Öffentlich“.
- **Preis:** kostenlos. **Regionen:** alle.
- **Händlerstatus (EU, DSA):** „Kein Händler“ (kostenloses Privatprojekt).

## Store-Version und die Entwickler-Version

Beide sind derselbe Code. Chrome setzt bei Store-Installationen `update_url` ins Manifest; daran erkennt background.js
die Store-Version und schaltet die Live-Updates (Dateien auf der Platte alle 6 s prüfen) ab. Store-Nutzer bekommen
Updates über den Store, nach Googles Prüfung (meist Stunden bis wenige Tage). Der Entwickler behält die entpackte Version mit
Live-Updates. Nie beide gleichzeitig aktiv lassen, sonst zählen zwei Zähler.

Für ein Update im Store: Version in src/manifest.json erhöhen, committen, `sh scripts/package.sh`, ZIP im Dashboard
unter „Paket“ hochladen, zur Prüfung einreichen.
