# Floof – Übergabe für KI-Assistenten

Diese Datei ist der Einstieg für jede KI (oder jeden Menschen), die an Floof weiterarbeitet.
Lies sie ganz, bevor du etwas änderst. Sie beschreibt Produkt, Aufbau, Regeln, Entscheidungen,
offene Punkte – und wie der Besitzer arbeiten möchte.

---

## 1. Was Floof ist

iOS-App (SwiftUI, iOS 26, Liquid Glass) als **Gesundheits- und Medikamententagebuch für zwei
Wohnungskaninchen**, geführt von einem Paar auf **zwei iPhones** (Abgleich über iCloud Drive).

- Tiere (Demo-/Echtdaten): **Cinnamon** (Löwenköpfchen) und **Brownie** (Zwergkaninchen, hat **EC**
  und **Epilepsie**; Medikamente: **Panacur 0,35 ml 15:00**, **Gabapentin 0,15 ml 7:00 & 15:00**,
  **Vitamin B bei Bedarf**). Flüssiges wird mit der **Dosierspritze** gegeben.
- Gerät: faltbares „iPhone Duo“ – **außen 5,4"** (Einhand), **innen 7,6" 4:3** (zwei Spalten,
  Falz in der Mitte). Das Außendisplay hat eine **senkrechte** Kamera-Aussparung, innen keine.
  → Nichts an der Position der Dynamic Island festmachen (wurde versucht und wieder entfernt).
- Sprache der App: **Deutsch**. Code-Kommentare ebenfalls Deutsch.
- Kostenloser Apple-Account → Signatur gilt **7 Tage** (siehe §9).

---

## 2. Wie der Besitzer arbeiten möchte (wichtig!)

- **Vor größeren UI-Änderungen erst Bilder/Mockups zeigen**, dann bauen. Kleine Bugfixes direkt.
- „**Fix einfach nur den Bug**“ – bei Fehlern keine Design-Nebenbaustellen aufmachen.
- **Nicht bunt.** Ruhig, warm, professionell, „nicht nach KI aussehend“, keine Emojis in der UI.
- Antworten auf **Deutsch**, kurz, konkret; am Ende den Download-Link nennen.
- Nach jeder Änderung: committen, pushen, **CI-Build abwarten** (muss grün sein).
- Der Besitzer lädt das Projekt meist als ZIP des Arbeitsbranches oder per Mac-Update-Skript (§6).
  Repo: `github.com/cz8hy6d2wr-debug/Floof`, Arbeitsbranch bisher `claude/gracious-pasteur-aedufe`,
  ZIP: `https://github.com/cz8hy6d2wr-debug/Floof/archive/refs/heads/<branch>.zip`.
- Rückfragen nur, wenn wirklich nötig; bei Unklarheit lieber einen konkreten Vorschlag machen.

---

## 3. Aufbau

```
Floof.xcodeproj        zwei Ziele: Floof (App) + FloofWidgets (Widget-Erweiterung)
Floof/                 App-Code (Ordner wird automatisch synchronisiert, PBXFileSystemSynchronizedRootGroup)
  App/                 FloofApp (Einstieg), DemoMode
  Models/              Pet, CareEntry, DailyCheck, CareRoutine, Housing, Tagebuch, Schrank, AppData, Sync
  Store/               PetStore (+Doses/Cabinet/Diary/Pets/Hints/Activity/Transfer), SyncEngine/-Manager,
                       ReminderScheduler, WeatherStore, WidgetBridge (+FloofActions), GameState, PreviewData
  Lexicon/             Artikel, Futter-Check, RodiCare-Produkte (statische Inhalte)
  Views/               RootTabView + Today/History/Pets/More/Cabinet/Diary/Lexicon/Components/Shared/Theme
FloofWidgets/          Widgets (Nächste Gabe, Kurz-Check, Heute, Tagesüberblick, Sperrbildschirm) + Live-Aktivität
Shared/                in BEIDEN Zielen: WidgetSnapshot, App-Intents, DoseActivity, FloofIconSet, FloofIcons.xcassets
Design/source/         Quellen für Symbole & App-Icon (siehe Design/source/README.md); Design/alt = veraltet
scripts/               Mac-Auto-Update (Bauen, Signieren, Installieren auf beide iPhones)
.github/workflows/     build.yml (CI-Build), screenshots.yml (Simulator-Screenshots)
```

### Tabs
`Heute` · `Verlauf` · `Tiere` · `Mehr` (Mehr → Medikamentenschrank, Lexikon, Gemeinsam nutzen, Einstellungen, Möhren & Abzeichen).

### Datenfluss
- **Eine** Quelle: `PetStore.shared` (`@Observable`, `@MainActor`). Alle Änderungen laufen über
  `PetStore.update { }` → Zeitstempel (SyncEngine) → verzögertes Speichern (`DiskStore`, JSON in
  Documents: `floof-data.json`, Fotos in `Photos/`) → Widgets aktualisieren → Erinnerungen neu planen.
- Decoding ist **tolerant**: neue Felder immer **optional** anlegen (`var x: T?`), damit alte Daten und
  das andere iPhone (ältere Version) weiter funktionieren. Nie Felder umbenennen oder Typen ändern.
- **Abgleich** (zwei iPhones, ohne CloudKit): gemeinsame Datei `Floof-Gemeinsam.floof` + Ordner
  `Floof-Fotos` in einem iCloud-Drive-Ordner (Security-Scoped Bookmark). Merge pro Datensatz
  „neuester gewinnt“, Gaben/Checks/Gewichte vereinigt, Verlauf (Activity) nach ID. Hintergrund-Abgleich
  `app.floof.diary.sync`.
- **Export/Import**: eigener Typ `.floof` (`app.floof.diary.export`), AirDrop/Teilen.

### Widgets & Live-Aktivität
- App schreibt einen fertigen `WidgetSnapshot` (JSON) in die **App-Gruppe** `group.$(FLOOF_BUNDLE_ID)`;
  Widgets lesen nur. Ohne App-Gruppe zeigen Widgets „Floof öffnen“.
- Knöpfe in Widgets/Live-Aktivität sind `LiveActivityIntent`s → laufen **im App-Prozess**
  (`FloofActions`), damit Möhren, Schrank, Verlauf und Abgleich gleich funktionieren.
- Live-Aktivität startet, wenn eine Gabe in ≤ 3 h fällig ist (nur im Vordergrund möglich, kein Push).
  Anzeige: **Kreis, der sich bis zur Gabe füllt – ohne Uhrzeit/Countdown** (Besitzer-Wunsch).
  Das rechteckige Sperrbildschirm-Widget ebenso. Das kleine Homescreen-Widget zeigt noch einen Countdown.

### Wetter
- Open-Meteo (kostenlos, ohne Schlüssel), ungefährer Standort, 7-Tage-Vorhersage, Cache 1 h.
- Anzeige **nur im Wochenkalender** auf „Heute“: je Tag Symbol + Höchst-/Tiefsttemperatur
  (≥ 25° orange, ≤ 2° blau). Hinter dem **ganzen Kalender-Kasten** läuft eine leise Animation mit dem
  Wetter des **gewählten** Tages (`DayWeatherBackdrop`, mehrere Lagen gleichzeitig möglich).
- **Hinweise** unter „Für heute“ je nach **Haltung des Tiers** (`Pet.housing`: drinnen / gemischt /
  draußen), siehe `PetStore.weatherHints(for:)`.

### Kurz-Check
Täglich je Tier: Fressen, Köttel, Verhalten – optional **Hinterläufe** (`Pet.checksHindLegs`;
normal / wackelig / lahm). „lahm“, „gar nicht“, „keine“, „apathisch“ = Notfall-Hinweis.
Mit eingeschalteter Hinterlauf-Kontrolle gibt es zusätzlich die wöchentliche Routine
„Sohlen & Fersen kontrollieren“ (wunde Läufe).

---

## 4. Design-System

- **Farben** (`Theme`): hell Creme `#F4EDE3` / Espresso-Schrift `#2A1D15`; dunkel **OLED-Schwarz**
  mit Creme `#F3E9DC`. Akzent Möhrenorange (`#C9642A` hell / `#E0864A` dunkel) **sparsam**;
  Grün `leaf` nur für „erledigt“; `berry` nur für Warnungen.
- **Schrift**: Überschriften und große Zahlen **Serif (New York)** über `Theme.title/display/number`,
  sonst SF Pro. Abschnitts-Titel mit `.sectionLabel()` – **normale Schreibweise, keine Versalien**.
- **Flächen**: `glassPanel()` / `.card()` (Liquid Glass, feine Lichtkante, im Dunkeln kein Schatten).
  Hintergrund `ambientBackground()` = warmes Licht von oben (Neigung verschiebt es leicht, CoreMotion).
- **Symbole**: eigene gerenderte Bilder `fi.*`. Modelle liefern SF-Symbol-Namen, `FloofIconSet` bildet
  sie auf `fi.*` ab, `FloofIcon` zeigt sie (dunkle Kachel). Neue Motive: Quellen in `Design/source`.
  Medizin nach **Darreichungsform** im Schrank: flüssig → Dosierspritze, Tropfen → Tropfflasche,
  Tablette, Pulver → Beutel, Impfung → Spritze mit Nadel. **Nie** „leaf“ für Medizin (wird Heu).
- **App-Icon**: Logo A „Silhouette“ (cremefarbener Kaninchenkopf auf Espresso, Licht von oben).
- **Faltbar**: `DevicePosture` (.folded/.unfolded) per Environment; aufgeklappt `FoldColumns`
  (gleich breite Spalten, Abstand 32 pt genau auf dem Falz). Nichts über den Falz legen.
- **Bewegung**: ruhig (`.snappy`, `.smooth`), keine federnden Animationen, `reduceMotion` beachten.

---

## 5. Bauen & Prüfen

Es gibt hier **keinen Mac** in der KI-Umgebung – gebaut wird in GitHub Actions:

- **build.yml**: läuft bei jedem Push, `xcodebuild -target Floof -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO`
  (baut das Widget als Abhängigkeit mit). Fehler stehen im Job-Log (`grep error:`).
- **screenshots.yml** (manuell auslösen): Simulator-Screenshots in hell/dunkel, zugeklappt (iPhone 17 Pro)
  und aufgeklappt (iPad mini) → Branch `ci-screenshots`. Tabs `today today_d2 … history pets more`;
  `today_dN` = Kalender auf heute + N Tage.
- **Demo-Modus** (für Screenshots): Startargumente `-FloofDemo YES -FloofTab today|history|pets|more
  -FloofDay N` → Beispieldaten inkl. Beispielwetter, speichert nichts.
- GitHub-Zugriff in der Cloud-Umgebung nur über `gh api` (REST), z. B.
  `gh api repos/<owner>/Floof/commits/<sha>/check-runs`.
- Swift 5-Modus, Deployment-Ziel iOS 26.0, Xcode 26.

### Projektdatei
Beide Ziele nutzen synchronisierte Ordner – **neue Swift-Dateien einfach in den Ordner legen**, keine
pbxproj-Einträge nötig. `Shared/` gehört zu beiden Zielen. Build-Einstellungen:
`FLOOF_BUNDLE_ID` (Standard `app.floof.diary`), Widget = `$(FLOOF_BUNDLE_ID).widgets`,
App-Gruppe `group.$(FLOOF_BUNDLE_ID)` (Entitlements in `Floof/Floof.entitlements` und
`FloofWidgets/FloofWidgets.entitlements`), Widget-Code mit Bedingung `WIDGET_EXTENSION`.

---

## 6. Installation beim Besitzer (Mac)

- `scripts/install-auto-update.sh` richtet einen LaunchAgent ein (Mo & Do 20:00), der
  `scripts/floof-update.sh` startet: `git pull` → bauen & signieren (Team-ID, Bundle-ID aus
  `~/Library/Application Support/Floof/config`) → per `devicectl` auf **beide iPhones** installieren
  (`DEVICES`, getrennt durch `|`). Log: `~/Library/Logs/Floof-Update.log`, Mitteilung bei Erfolg/Fehler.
- Scheitert die Signatur wegen der App-Gruppe (kostenloser Account), baut das Skript automatisch
  **ohne Entitlements** neu (App läuft, Widgets ohne Daten).
- Bekannte Stolpersteine: Team-ID ohne „OU=“; Projekt **nicht in iCloud Drive oder Downloads**
  (macOS-Datenschutz → „Operation not permitted“); beim Selbstbauen in Xcode für **beide Ziele** das
  Team setzen.

---

## 7. Lexikon & Inhalte

Inhalte sind statisch in `Floof/Lexicon/*`. Medizinische Aussagen vorsichtig und allgemein halten,
bei Notfällen immer „Tierarzt“. Artikel-IDs werden aus Hinweisen verlinkt (`not-hitze`, `hal-draussen`,
`pfl-laeufe`, `kh-ec`, `not-fressen`, `not-erste-hilfe` …) – IDs nicht umbenennen.
RodiCare (alfavet): Produkte haben unterschiedliche Darreichungsformen – das Symbol folgt der im
Schrank eingetragenen Form, nicht der Marke.

---

## 8. Entscheidungen (nicht rückgängig machen ohne Rückfrage)

- Dynamic-Island-Animationen **entfernt** (Aussparung am Duo nicht erkennbar/senkrecht).
- Wetter nur im Kalender-Kasten, nicht als Vollbild-Hintergrund, keine Wetterzeile unter der Überschrift.
- Untere „Gegeben“-Leiste über den Tabs **entfernt** (Abhaken in Liste, Widget, Live-Aktivität).
- Live-Aktivität ohne Zeitangabe, nur Fortschrittskreis.
- Abschnitts-Titel in normaler Schreibweise, Hintergrundlicht gedämpft (Feinschliff „unslop“).
- Haltung und Hinterlauf-Kontrolle **pro Tier** (synchronisiert), nicht als globale Einstellung.

---

## 9. Offene Punkte / Ideen

- **Nicht auf echtem Gerät geprüft**: Widgets (App-Gruppe mit kostenlosem Account?), Live-Aktivität,
  echtes Wetter/Standort, neue Hinterlauf-Kontrolle.
- Kleines Homescreen-Widget „Nächste Gabe“ evtl. auch auf Kreis ohne Zeit umstellen (Besitzer fragen).
- Optional: GitHub baut eine unsignierte `.ipa` + SideStore-Quelle, damit die App auf dem iPhone selbst
  alle paar Tage neu signiert wird (SideStore + Kurzbefehle-Automation). Noch **nicht** eingerichtet.
  Die 7-Tage-Grenze selbst wird **nicht** umgangen – das ist bewusst ausgeschlossen.
- README beschreibt Bedienung grob; diese Datei ist maßgeblich.

---

## 10. Checkliste für jede Änderung

1. Bestehende Muster nutzen (PetStore.update, FloofIcon, Theme, glassPanel, sectionLabel).
2. Neue gespeicherte Felder **optional**; keine Umbenennungen.
3. Zugeklappt **und** aufgeklappt, hell **und** dunkel bedenken.
4. Deutsche, kurze, menschliche Texte, keine Emojis, keine Ausrufezeichen in UI-Texten.
5. Commit (deutsche Nachricht), Push, CI grün abwarten; bei UI-Änderungen Screenshots ansehen.
6. Dem Besitzer kurz auf Deutsch berichten + ZIP-Link des Branches.
