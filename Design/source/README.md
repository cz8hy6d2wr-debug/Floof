# Design-Quellen

Alles, woraus die Grafiken in `Shared/FloofIcons.xcassets` und `Floof/Assets.xcassets` erzeugt wurden.
Die PNGs im Asset-Katalog sind **gerendert** – geändert wird hier, dann neu exportieren.

| Ordner/Datei | Inhalt |
|---|---|
| `icons.py` | Symbolsatz v1 als Python-Dict (`sym`) + gemeinsame SVG-Verläufe (`defs`). Schreibt `out/<name>.svg`. |
| `icons2_new.py` | Symbolsatz v2: `NEW` (überschreibt/ergänzt v1: dosierspritze, tropfflasche, tablette, pulver, heu, zaehne, fell, verhalten) und `DEFS` (erweiterte Verläufe). |
| `symbols-v1/`, `symbols-v2/` | Die einzelnen Symbole als fertige SVG (64 × 64). **Aktuell gilt v2, wo vorhanden, sonst v1.** |
| `export.js`, `export2.js` | Playwright-Skripte: SVG → PNG @2x/@3x mit transparentem Hintergrund. |
| `app-icon/` | App-Icon „Silhouette“ (Logo A): hell, dunkel, getönt, und das Zeichen `A_mark.svg` (Vorlage für `FloofMark`). `exp3.js` rendert 1024 px. |
| `tab-glyphs/` | Linien-Glyphen für die Tab-Leiste (Vorlage-Rendering, einfarbig). |

Stil der Symbole: Gegenstände mit weichem Licht von oben, Creme `#F3E9DC`/`#FBF5EC`, Möhrenorange `#E0864A`→`#C2531F`,
warmes Holz, leichter Schlagschatten; gezeigt auf dunkler Kachel (`IconTileBackground`) in hell **und** dunkel.

Export (Node mit Playwright):

```
node export2.js          # erwartet out2/<name>.svg im aktuellen Ordner
```

Danach die PNGs als `fi.<name>@2x.png` / `@3x.png` in `Shared/FloofIcons.xcassets/fi.<name>.imageset/` legen.
