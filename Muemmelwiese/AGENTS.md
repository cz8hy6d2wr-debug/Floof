# Übergabe für KI-Assistenten: Mümmelwiese

Diese Datei fasst alles zusammen, was eine KI (oder ein Mensch) braucht, um an diesem Projekt weiterzuarbeiten.
Funktionsübersicht für Spielerinnen und Spieler: siehe `README.md`.

## 1. Was ist das?

- iOS-Spiel in **SwiftUI für iOS 26**, Xcode 26, Sprache **Swift 5** (nicht Swift-6-Modus).
- Eine gemütliche Auffangstation für Kaninchen, im Stil eines Tamagotchi. Fundtiere werden gezähmt, gepflegt, geimpft und in ein Zuhause vermittelt.
- Sprache im Spiel und in Code-Kommentaren: **Deutsch** (mit Umlauten in Texten, ohne Umlaute in Bezeichnern).
- Die Grafik ist komplett mit `Canvas` gezeichnet; außer dem App-Icon gibt es keine Bilddateien. Die Geräusche werden live erzeugt; es gibt keine Audiodateien.

## 2. Feste Wünsche der Auftraggeberin / des Auftraggebers (unbedingt einhalten)

- **Keine Zucht.** Es gibt keine Babys und keine Vermehrung. Partner-Kaninchen werden nur zusammen vermittelt.
- Die Tierärztin heißt **Dr. Wagner**, die Nachbarin **Edith**.
- Der Stil soll **realistischer** werden, aber im Code gezeichnet bleiben. Blender und 3D wurden ausprobiert und **verworfen**.
- Die Wiese ist sanft: Kein Tier stirbt oder verhungert.
- Grillen-Geräusche wurden auf Wunsch **entfernt**; bitte nicht wieder einbauen.
- Ein ausgeliefertes ZIP enthält **nur** den Ordner `Muemmelwiese/`, nicht das Schwesterprojekt Floof aus demselben Repository.
- Ohne ausdrückliche Zustimmung nichts veröffentlichen (keine Releases, kein App Store).
- Gewünscht sind Bedienelemente, die auf iPhone 17 und 17 Pro nicht am Rand abgeschnitten werden, und gut lesbare Zahlen.

## 3. Projektaufbau

```
Muemmelwiese/
├─ Muemmelwiese.xcodeproj     (nutzt PBXFileSystemSynchronizedRootGroup)
├─ README.md, AGENTS.md, Bilder für die README
└─ Muemmelwiese/
   ├─ App/MuemmelwieseApp.swift
   ├─ Assets.xcassets
   └─ Game/   (~14 600 Zeilen)
```

**Achtung:** Jede Datei unter `Muemmelwiese/Muemmelwiese/` wird automatisch Teil der App (synchronisierte Gruppe). Neue `.swift`-Dateien braucht man nicht im Projekt einzutragen. **Keine Fremdordner** (Caches, Grafiken, Skripte) dort ablegen, sonst landen sie im App-Bundle.

| Datei | Inhalt |
|---|---|
| `GardenModels.swift` | Datenmodelle: `GardenRabbit`, `GardenSave` (Spielstand, Raster 16×22), `GardenInventory`, `GardenFoodKind`, `DecorKind`, `HomeStyle`, `CarrotSlot`/`GardenCrop`, `GardenDemo`, Design-Farben `MTheme`, Modifier `.linen(...)` |
| `GardenGame.swift` | `@MainActor @Observable final class GardenGame`: Simulation (Tick `step(_:)`), Wetter, Gras, Beet, Kaninchen-KI (`RabbitActor`, Modi wie graze/eat/sleep/dig/play/cuddle/allogroom), Berührungen (`tap`, touchBegan/Moved), Speichern und Laden, Demo-Spielstände |
| `GardenRenderer.swift` | `enum GardenRenderer`: zeichnet alles. `draw()` legt die Reihenfolge fest: Hintergrund (gecacht) → Himmel → Regenbogen → Rasen → Haus → Beet → Dinge und Kaninchen Reihe für Reihe → Wildtiere → Schmetterlinge → Partikel → Nacht/Regen/Schnee/Nebel |
| `GardenView.swift` | Hauptoberfläche: HUD, Werkzeugleiste, Menü (Einstellungen), Zen-Modus, Sheets |
| `Station.swift`, `StationViews.swift`, `Progression.swift` | Station, Aufgaben, Level/XP, Vermittlung (Wünsche der Adoptierenden je Rasse), Ausbauten (`StationUpgrade`) |
| `CareRoom.swift` | Pflegeraum (Krallen, Gesundheitscheck, gründliches Bürsten) |
| `TownMap.swift` | Dorfkarte: Praxis, Tierhandlung, Baumarkt, Edith |
| `Guide.swift` | Leitfaden „Erste Schritte“ (10 Schritte) |
| `Events.swift` | Feste: Ostern, Kürbisfest, Weihnachten (Adventskalender, Festmarken) |
| `House.swift`, `IndoorRoom.swift`, `Conservatory.swift` | Haus-Menü, Innengehege (Wärmelampen, Einrichtung), Wintergarten (begehbar) |
| `Parcours.swift` | Kaninhop-Parcours und Turniere |
| `Wildlife.swift` | Igel (nachts, nicht im Winter), Vögel im kurzen Gras, Regenbogen nach Regen; Zeichnen als `extension GardenRenderer` |
| `SoundScape.swift` | `AVAudioEngine` + `AVAudioSourceNode`: Vögel, Wind, Regen, Mümmeln, Zen-Musik (Karplus-Strong). Kategorie `.ambient` |
| `RealWeather.swift` | Wetter von draußen über Open-Meteo |

## 4. Wichtige Regeln im Code (Fallstricke)

1. **Leistung:** Der schnell wechselnde Simulationszustand ist `@ObservationIgnored`. Die Oberfläche wird über `hudTick &+= 1` angestoßen, nicht durch Beobachtung einzelner Felder. Neue schnelle Zustände ebenfalls `@ObservationIgnored` machen.
2. **Swift-Exklusivität (hat schon einen Startabsturz verursacht):** Niemals `save.x?.append(...)` schreiben, wenn die Argumente berechnete Eigenschaften lesen, die selbst `save` lesen (z. B. `level`). Erst in eine lokale Variable rechnen, dann zuweisen:
   ```swift
   let lvl = level
   let extra = GardenQuest(goal: .sammeln, target: 8, stars: 30 + lvl * 2, xp: 30 + lvl * 4)
   save.quests = (save.quests ?? []) + [extra]
   ```
3. **Spielstand abwärtskompatibel:** Neue Felder in `GardenSave`/`GardenRabbit` immer **optional** (`var x: T?`) oder mit `decodeIfPresent` und Standardwert. `GardenGame.decode` rechnet alte Raster (10×14) auf 16×22 um.
4. **Audio-Thread:** Der Render-Block von `AVAudioSourceNode` wird in einer `nonisolated static func` gebaut, damit er nicht auf den MainActor festgelegt wird. Im Audio-Takt keine Speicher-Anforderungen und keine Sperren.
5. **Koordinaten:** Die Welt läuft von 0…1 (x) und 0…1 (y, ab Rasenoberkante). `game.screen(x,y)` und `game.world(p)` rechnen um, `game.scale(atY:)` liefert die Perspektivgröße. `maxY` hält Tiere von der Werkzeugleiste fern.
6. **Design „Leinen“:** Farben kommen aus `MTheme` (`carrotDeep #B9531A`, `linen #FBF6EC`, `linenRaised #F1E8D8`, `ink #2A2118`, `inkSecondary`, `inkMuted`). Für Flächen dient `.linen(in: shape, active:, tint:)` statt `glassEffect`. Kein Emoji in Knöpfen.
7. **Hintergrund-Cache:** `GardenRenderer.BackdropCache.prepare` rendert den fernen Hintergrund per `ImageRenderer` und ist nach Stunde, Regen und Jahreszeit geschlüsselt. Änderungen am Hintergrund müssen den Schlüssel berücksichtigen.
8. Bei `Canvas` gilt: Pfade bündeln (viele Halme in einem `Path`), sonst bricht die Bildrate ein. `lowPower` reduziert Effekte.

## 5. Bauen, Testen, Screenshots

- Lokal: Projekt in Xcode 26 öffnen, Team wählen, starten.
- Demo-Start für feste Bilder: Startargumente `-MuemmelDemo YES -MuemmelScreen <name>`. Mögliche Namen sind `day, night, winter, wish, fell, wintergarten, landhaus, landhaus-nacht, indoor, event, map, careplan, station, adoption, shop, landscape`. Optional kommt `-MuemmelEvent ostern|kuerbisfest|weihnachten` dazu.
- Im Demo-Modus laufen keine Geräusche, die Uhrzeit ist fest, und Wildtiere stehen gleich da.
- Im Original-Repository gibt es GitHub-Actions-Workflows (`.github/workflows/`, liegen nicht in diesem Ordner):
  - `build.yml` baut bei jedem Push.
  - `screenshots.yml` wird von Hand gestartet, mit der Option `nur_muemmelwiese`. Es fotografiert alle Demo-Bildschirme im Simulator, startet das Spiel zusätzlich zweimal normal und meldet „LÄUFT“ oder „ABGESTÜRZT“ samt Absturzberichten.
- Es gibt keine Unit-Tests. Kontrolliert wird über Build, Screenshots und Start-Check.

## 6. Stand und mögliche nächste Schritte

Fertig sind unter anderem: Leitfaden, Feste, Innengehege, Wintergarten, Haus-Menü, Parcours, Beet mit Schnecken, pflanzbare Bäume, verschiebbare Deko, Zen-Modus, Fell-Bürsten, gegenseitiges Putzen, Wildtiere, Geräusche.

Offene Ideen und Hinweise:
- Die Vögel sind recht klein und könnten größer werden.
- Der Igel erscheint im Winter nicht (Winterschlaf), deshalb sieht man ihn auf Winter-Screenshots nicht.
- Die Lautstärke der Geräusche ist noch nicht auf einem echten Gerät abgestimmt.
- Ein leises Windrauschen läuft immer mit (in `SynthState.next()`); bei Wunsch lässt es sich entfernen.

## 7. Arbeitsweise, die sich bewährt hat

- Antworten an die Auftraggeberin / den Auftraggeber auf **Deutsch**, kurz und konkret.
- Nach jeder Änderung bauen, Screenshots anschauen und das ZIP (nur `Muemmelwiese/`) liefern, wenn danach gefragt wird („Schick mir das ZIP wenn fertig“).
- Sichtbare Probleme (abgeschnittene Zahlen, Überlappungen, Ränder) anhand von Screenshots prüfen, bevor etwas als fertig gemeldet wird.
