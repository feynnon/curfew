# Feed-Limit (LinkedIn + YouTube)

> Teil von [Momban](../README.md). Mit Momban verbunden gelten die Grenzen über Momban (Senken sofort, Erhöhen nach 24 h, auch per `momban set youtube 45`), und während der Nachtruhe sind LinkedIn und YouTube ganz zu. Ohne Momban läuft die Erweiterung allein wie bisher.

> Agents: start with [CLAUDE.md](CLAUDE.md) and [docs/decisions.md](docs/decisions.md).

Kleine Chrome-Extension (Manifest V3) gegen Endlos-Feeds. **LinkedIn:** Feed mit Tagesbudget.
**YouTube:** 1 Stunde Videos am Tag, kein Empfehlungs-Feed, keine Shorts.

## LinkedIn

Begrenzt **nur den LinkedIn-Feed**.
Nachrichten, Jobs, Profile, Suche, Benachrichtigungen und einzelne Beiträge (`/feed/update/…`) bleiben immer frei.

- Tagesbudget: **20 Minuten aktive Feed-Zeit oder 20 Beiträge**, was zuerst erreicht ist.
  - Zeit zählt nur, wenn der Feed-Tab sichtbar und fokussiert ist und in den letzten 60 s gescrollt/bewegt/getippt wurde.
  - Ein Beitrag zählt, sobald er zur Hälfte (bzw. 300 px bei sehr langen Beiträgen) im Bild war, jeder nur einmal.
- Danach ist der Feed **bis Mitternacht weg**: Beitragsliste ausgeblendet, keine Scrollbar, ein ruhiger Hinweis mit Links zu Nachrichten, Jobs, Benachrichtigungen, Netzwerk. Kein „Trotzdem weiter“.
- **Selbst sperren:** Knopf „Feed sperren“ in der Leiste über dem Feed oder „Feed jetzt sperren“ im Popup. Gesperrt zählt nichts.
  **Wieder freigeben** geht nur, solange vom Tagesbudget etwas übrig ist. Die Sperre bleibt, bis du sie aufhebst (auch über Nacht).
- **Timer immer sichtbar:** Zahl am Extension-Symbol in der Chrome-Leiste = Restminuten (`aus` = selbst gesperrt, `zu` = aufgebraucht).
  Klick darauf zeigt Restzeit, Restbeiträge, Sperren/Freigeben und die Einstellungen. Im Feed zusätzlich eine Leiste direkt über den Beiträgen (Restzeit, Restbeiträge, Fortschrittsbalken, „Feed sperren“), die beim Scrollen oben stehen bleibt.
- **Rechte Seitenleiste im Feed** (Puzzle-Spiele, „Add to your feed“, Werbung) ist immer ausgeblendet; auf Profilen, Jobs usw. bleibt sie.
- Einstellungen (im Popup unter „Tagesbudget ändern“): **Senken wirkt sofort, Erhöhen erst ab morgen.**
- Keine Daten verlassen den Rechner: kein Netzwerk, kein Tracking, nur `chrome.storage.local`.

## YouTube

- **Tageslimit: 60 Minuten Videos.** Es zählt nur, solange ein Video wirklich läuft (Pause, Ende, Laden und die
  stummen Vorschauen beim Überfahren von Thumbnails zählen nicht; ein Video in einem Hintergrund-Tab zählt, auch Werbung).
  - **Timer oben:** neben dem YouTube-Logo „Noch 42:13“ (grüne Pille mit Play-/Pause-Zeichen; rot in den letzten 5 Minuten),
    dazu eine dünne Linie ganz oben im Fenster, die sich mit der verbrauchten Zeit füllt. Auch im Popup („YouTube heute“)
    und im Tooltip des Extension-Symbols.
  - **Danach ist ganz YouTube bis Mitternacht gesperrt:** jede Seite zeigt nur noch „YouTube für heute gesperrt.“,
    jedes Video wird angehalten, auch eins, das jemand per Tastatur startet. Kein „Trotzdem weiter“.
  - Ändern im Popup unter „Tagesbudget ändern“ → „YouTube-Minuten pro Tag“; Senken wirkt sofort, Erhöhen erst ab morgen.
  - Gespeichert als `ytState: { day, usedMs }`, Grenze in `settings.ytMaxMinutes` (Standard 60).
  - Gilt für `www.youtube.com` (auch eingebettete Mini-Player dort), nicht für music.youtube.com oder in andere Seiten eingebettete Videos.
- **Startseite:** kein Video-Raster, keine Themen-Chips, stattdessen ein Hinweis mit Link zu den Abos.
- **Voll sichtbar:** Suche (`/results`), Abos (`/feed/subscriptions`), Kanäle (`/@…`), jeweils ohne Shorts.
- **Neben einem Video:** höchstens 5 Vorschläge (nur echte Videos, keine Mixe/Shorts, keine Werbung, kein Nachladen beim Scrollen), keine Themen-Chips, keine Vorschläge am Videoende (Playlist-Leiste bleibt).
- **Kommentare:** nur die ersten 30, danach lädt nichts mehr nach (Antworten darunter bleiben aufklappbar).
- **Kinomodus** schaltet sich bei jedem Video ein. Schaltest du ihn bei einem Video aus (`t`), bleibt er dort aus; das nächste Video startet wieder im Kinomodus.
  Zurücknehmen: Abschnitt 2 in `src/youtube.css` löschen.
- **Shorts nirgends:** Regale, einzelne Shorts in Listen, Menüeintrag, Kanal-Reiter, Such-Chip. Ein `/shorts/…`-Link
  führt zu den Abos.

YouTube hält ein einziges `<ytd-browse>`, dessen `page-subtype` je nach Seite wechselt (`home`, `subscriptions`,
`channels`); darum erledigt `src/youtube.css` fast alles, `src/youtube.js` nur Hinweis, Such-Chip und `/shorts/`-Umleitung.
Selektoren am 11.12.2026 im echten YouTube geprüft.

## Installation (einmalig, in Chrome)

1. `chrome://extensions` öffnen, oben rechts **Entwicklermodus** einschalten.
2. **Entpackte Erweiterung laden** → Ordner `extension/build` im Momban-Repo wählen (vorher einmal `sh extension/scripts/deploy.sh`)
   (im Dateidialog `Cmd+Shift+G`, Pfad einfügen, Enter, „Auswählen“).
3. Puzzle-Symbol rechts neben der Adressleiste → bei „LinkedIn Feed-Limit“ auf die **Stecknadel**, damit der Timer immer sichtbar ist.

Danach nie wieder: siehe Live-Updates.

## Live-Updates (ohne Neuladen in Chrome)

`extension/build/` ist der Ordner, den Chrome lädt. Er ist nicht im Git, sondern wird bei **jedem Commit auf `main`**
vom Hook `.githooks/post-commit` (und `post-merge`) aus dem committeten `src/` befüllt (`scripts/deploy.sh`).
Uncommittete Zwischenstände landen also nie im Entwickler-Chrome.

Die Extension merkt Änderungen selbst; der Service Worker schaut alle 6 s nach:

| Geändert | Was passiert | Sichtbar nach |
|---|---|---|
| `content.js`, `content.css`, `youtube.js`, `youtube.css`, `shared.js` | werden neu in offene LinkedIn-/YouTube-Tabs eingespielt; die alte Kopie im Tab tritt ab | ≤ 6 s, ohne Tab-Reload |
| `options.html/js` (Popup) | Chrome liest sie bei jedem Öffnen frisch | sofort |
| `manifest.json`, `background.js`, `shared.js` | Extension lädt sich selbst neu (`chrome.runtime.reload()`), spielt sich danach in offene Tabs ein | ≤ 10 s |

Warum das so geht: Bei entpackten Erweiterungen liest Chrome eigene Dateien (`fetch(chrome.runtime.getURL(…))`,
`scripting.executeScript({files})`) frisch von der Platte; im Manifest eingetragene Content-Scripts dagegen nur beim Laden.
Darum spielt der Service Worker die Feed-Logik selbst ein (`webNavigation.onCommitted`) statt per `content_scripts`.
Alarme unter 30 s erlaubt Chrome nur entpackten Erweiterungen.

Einrichten nach dem Klonen: `git config core.hooksPath .githooks` und einmal `sh scripts/deploy.sh`.

## Sprachen

Deutsch und Englisch. Texte in `src/i18n.js`; nur Name und Beschreibung fürs Manifest/den Store in `src/_locales/`.
Ohne Auswahl gilt die Browsersprache (Deutsch, sonst Englisch). Umstellen im Popup unter „Tagesbudget ändern“ →
„Sprache · Language“. Installationen von vor 0.4 (nur die Entwickler-Installation) wurden beim Update auf Deutsch festgelegt, weil deren
Chrome auf Englisch läuft.

## Chrome Web Store

Dieselbe Extension kann in den Chrome Web Store. Chrome schreibt bei jeder Store-Installation `update_url` ins Manifest;
daran erkennt `background.js` die Store-Version und schaltet die Live-Updates ab (kein Prüfen der eigenen Dateien,
Badge-Alarm jede Minute). Store-Nutzer bekommen Updates über den Store.

- Paket: `sh scripts/package.sh` → `dist/feed-limit-<version>.zip` (aus dem committeten `src/` von HEAD)
- Bilder: `node scripts/store-assets.mjs` → `store/de/*.png`, `store/en/*.png` (echte Renders der Extension auf den Test-Nachbauten)
- Texte, Berechtigungs-Begründungen, Datenschutz-Angaben: `store/LISTING.md`, `store/PRIVACY.md`
- Entwickler-Konto (einmalig 5 US-$): https://chrome.google.com/webstore/devconsole

## Wie es LinkedIn erkennt

LinkedIns Klassen sind gehasht und ändern sich ständig, daher nutzt die Extension Struktur, Test-IDs und ARIA
(Stand 11.12.2026, im echten Feed geprüft):

| Was | Selektor |
|---|---|
| Feed-Liste | `[data-testid="mainFeed"]` (Fallback: `[role=list][componentkey*=mainFeed]`, altes UI `.scaffold-finite-scroll`) |
| Beitrag | `[role=listitem][componentkey^="update-card"]` (Fallback: altes UI `[data-id^="urn:li:activity"]`, `.feed-shared-update-v2`) |
| Scroll-Container | `main#workspace` (die Seite selbst scrollt nicht) |

LinkedIn ist eine SPA: Das Content-Script prüft den Pfad jede Sekunde und reagiert auf `popstate`.
Wenn LinkedIn das Markup umbaut, zuerst die Selektoren oben in `src/content.js` und `src/content.css` anpassen.

## Wenn LinkedIn oder YouTube umbauen

Beide Seiten ändern ihr Markup regelmäßig. Drei Ebenen sorgen dafür, dass das nicht still durchrutscht (Stand 13.12.2026):

1. **Erkennung über Dinge, die sich kaum ändern.** YouTube: Vorschläge, Shorts und Kommentare findet `youtube.js` über
   Links (`/watch?v=`, `/shorts/`) und die Regel „eine Karte ist die größte Box um genau einen Video-Link“, nicht über
   Element-Namen. Die Namen in `youtube.css` sind nur die schnelle erste Ebene gegen Aufblitzen.
   Kommentare: die ersten 30 Kinder der Kommentarliste, egal wie sie heißen; der „Mehr laden“-Auslöser ist immer das letzte.
2. **Im Zweifel zu, nicht auf.** LinkedIn: Erkennt die Extension die Feed-Liste nicht mehr, blendet eine Sperre die ganze
   Feed-Seite aus (Karte darüber). Gezählt wird dann nur noch die Zeit. YouTube: Taucht auf der Startseite doch ein
   Video auf, geht es zu den Abos. Neben Videos: Werden keine Vorschläge erkannt, wird keiner gezeigt.
3. **Selbstcheck mit Meldung.** Jede Seite prüft nach ein paar Sekunden das Ergebnis (zu viele Vorschläge sichtbar,
   Shorts sichtbar, Feed-Liste fehlt, Beiträge nicht erkannt, Notfall-Weg aktiv). Dann steht am Extension-Symbol ein
   **`!`** (z. B. `12!`) und im Popup ein gelber Kasten mit dem Problem. Die Meldung verschwindet von selbst, sobald der
   Check wieder passt. Gespeichert in `chrome.storage.local` unter `health`; geschrieben nur vom Service Worker.

Reparatur: Selektor in `src/` anpassen, `npm test`, auf `main` committen. Das Entwickler-Chrome hat die Änderung nach ~6 s,
ohne Neuladen. Der Test „Robustness“ (Abschnitt 12 in `test/e2e.mjs`) benennt alle Elemente der Nachbauten um und prüft,
dass die Sperren trotzdem halten und das Problem gemeldet wird.

## Grenzen (ehrlich)

- Ein Umbau, der auch die URLs ändert (z. B. Shorts nicht mehr unter `/shorts/`), rutscht durch die Notfall-Ebene;
  dann hilft nur ein Update der Selektoren. Den LinkedIn-Feed kann kein automatischer Test gegen das echte LinkedIn prüfen (Login).
- Die Extension lässt sich in `chrome://extensions` jederzeit ausschalten. Sie ist eine Bremse, kein Tresor.
- Gilt nur in diesem Chrome-Profil. Andere Browser, Profile und die **LinkedIn-App am Handy** erreicht sie nicht.
  Fürs Handy: Bildschirmzeit-Limit für die LinkedIn-App (iOS: Einstellungen → Bildschirmzeit → App-Limits) oder App löschen.

## Test

Headless, ohne echtes LinkedIn/YouTube und ohne Cookies: Playwright lädt eine Kopie von `src/` in Chromium und liefert
für jede Anfrage einen lokalen Nachbau mit dem echten Aufbau (`test/mock-feed.html`, `test/mock-youtube.html`).

```sh
npm install
npx playwright install chromium
npm test            # 72 Prüfungen (Deutsch) + 10 Store-/Englisch-Prüfungen (test/store.mjs), Screenshots in test/out/
node scripts/make-icons.mjs   # Icons neu rendern
```

Geprüft wird: Zähler, Sperre nach N Beiträgen und nach Zeit, keine Scrollbar, Nachrichten/Jobs/Einzelbeitrag frei
(auch per SPA-Navigation), Sperre übersteht Neuladen, Erhöhen entsperrt heute nicht, neuer Tag = neues Budget,
kein Zählen ohne Eingabe, Selbst-Sperren/Freigeben (Feed und Popup), keine Freigabe bei aufgebrauchtem Budget,
Badge am Symbol (`60`/`aus`/`zu`), Live-Update von `content.js` in einen offenen Tab ohne Doppelzählung,
helle Karte trotz dunklem macOS, YouTube (Startseite leer, Abos/Suche/Kanal voll, Shorts überall weg, `/shorts/`-Umleitung).

Im echten Chrome geprüft (11.12.2026): Live-Update einer CSS/JS-Änderung in einen offenen Tab (0,5 s) und
Selbst-Neuladen nach Manifest-Änderung (2 s, Erweiterung bleibt aktiv, neue Rechte ohne Klick). Nicht headless prüfbar: Hintergrund-Tabs (Headless meldet jeden Tab als sichtbar) und das
Selbst-Neuladen (`chrome.runtime.reload()` schaltet per Kommandozeile geladene Test-Erweiterungen ab, entpackt installierte nicht).
