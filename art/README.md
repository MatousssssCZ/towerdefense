# Grafika pro Bramblewatch

**Stav:** zapojený balíček G „Grafika_01“ (90 ID, z toho všech 51 požadovaných P1–P3). Obsah `preview/art` z balíčku je tu beze změny; `dekorace.json` jsou doporučené pozice dekorací z `docs/`. Popis zapojení je ve `vystupy/GRAFIKA_INTEGRACE.md`.

Hra kreslí všechno kódem (`scripts/view/figures.gd`), dokud pro dané ID nedostane obrázek. Obrázky se zapisují do `art/manifest.json` a klíčem je ID z `vystupy/POZADAVKY_GRAFIKA.csv`. Ten seznam odpovídá `predani/art/Podklady.csv`, řádky P1–P3.

## Pravidla pro PNG

- Formát PNG s alfou v sRGB, export v 1× a bez bílého lemu.
- Budovy mají plátno 192 × 192 a kotvu (96, 168). Kotva je bod, kde budova stojí na zemi. Všechny stupně I–III ji sdílejí.
- Jednotky mají plátno 96 × 96 a kotvu (48, 76), tedy bod mezi chodidly. Kreslí se z profilu s pohybem doprava; hra je při pohybu doleva zrcadlí.
- Stavy jednotek a počet kreseb při 12 fps: idle 4, walk 8, attack 6, hit 2, fall 6.
  - U útoku přijde úder na 3. kresbu. Hra tu kresbu ukáže přesně v kroku, kdy simulace udělí zásah.
- Pozadí `bw_ground` a `bw_road` mají 1920 × 1080. Jakmile je dodaný `bw_road`, hra cestu sama nekreslí.
- Názvy souborů jsou malými písmeny, bez mezer a diakritiky, například `art/units/bw_guard_walk_01.png`.

## Zápis do manifestu

```json
{
  "bw_archer_t1": {
    "frames": ["res://art/towers/bw_archer_t1.png"],
    "canvas": [192, 192], "anchor": [96, 168], "fps": 0, "loop": false
  },
  "bw_guard_walk": {
    "frames": ["res://art/units/bw_guard_walk_01.png", "…", "res://art/units/bw_guard_walk_08.png"],
    "canvas": [96, 96], "anchor": [48, 76], "fps": 12, "loop": true
  }
}
```

`canvas` a `anchor` lze vynechat; pak platí hodnoty ze seznamu požadavků. Odlišná kotva v manifestu má přednost.

## Co hra udělá, když obrázek chybí nebo je vadný

- Hra nespadne. Dál použije zástupnou kresbu a ID zapíše do přehledu chybějící grafiky (Vývojář → Seznam chybějící grafiky).
- Obrázky nemají vliv na průběh bitvy. Simulace běží stejně s grafikou i bez ní, ověřuje to test T15.

Po přidání PNG otevři projekt jednou v Godotu 4.8, aby se obrázky naimportovaly. Teprve pak udělej export.
