# Floof

Tiertagebuch mit Medikamentenplan und Medikamentenschrank – SwiftUI, Liquid Glass,
optimiert für faltbare iPhones (Außen- und Innendisplay).

## Öffnen & starten

1. `Floof.xcodeproj` in Xcode 26 (oder neuer) öffnen.
2. Unter *Signing & Capabilities* dein Team wählen.
3. Auf iPhone oder Simulator starten (Mindestversion iOS 26 – wegen Liquid Glass).

Beim ersten Start: Tier anlegen oder unter *Tiere → Einstellungen → Floof-Export laden*
einen bestehenden Export importieren.

> **Für KI-Assistenten und Mitentwickler:** Alles Wichtige – Aufbau, Regeln, Entscheidungen,
> offene Punkte – steht in [`AGENTS.md`](AGENTS.md).

## Bereiche

| Tab | Inhalt |
|---|---|
| **Heute** | Satz zum Tag, Countdown bis zur nächsten Gabe, Wochenkalender mit Wetter, Gaben zum Abhaken, Kurz-Check (Fressen, Köttel, Verhalten, optional Hinterläufe), „Für heute“-Hinweise, Mittel „wenn nötig“ |
| **Verlauf** | Wer hat wann was gemacht (auch vom zweiten iPhone), Tagebuch-Einträge, Filter |
| **Tiere** | Profile, Gewicht, Gesundheitsverlauf, Medikamente, Pflege-Routinen, Haltung; aufgeklappt Liste/Detail oder Duo-Ansicht |
| **Mehr** | Medikamentenschrank, Lexikon, Gemeinsam nutzen (iCloud Drive), Einstellungen & Teilen, Möhren & Abzeichen |

Dazu Widgets (Homescreen & Sperrbildschirm) und eine Live-Aktivität für die nächste Gabe.

## Faltbares iPhone

- **Erkennung:** Seitenverhältnis + Size Class der verfügbaren Fläche (`DevicePosture`)
- **Zugeklappt (5,4"):** Einhand-Layouts, wichtigste Aktionen im Daumenbereich
- **Aufgeklappt (7,6", 4:3):** zwei gleich breite Spalten (`FoldColumns`), der Abstand liegt auf dem Falz
- **Nahtloser Wechsel:** ein NavigationStack pro Tab; Editoren und Auswahl überstehen das Falten

## Aufbau

Siehe [`AGENTS.md`](AGENTS.md#3-aufbau).
