# Práce pro Claude Code – Bramblewatch

Hlavní zadání: `predani/Bramblewatch_zadani_pro_Claude.md` + `predani/qa/Doplnky.md` (předání 1.2). Stav práce: `STAV.md` (průběžně aktualizovat). Odpovídej česky, uživatel (Matouš) není programátor.

## Pravidla

- Neměň ceny, statistiky, vlny ani zdroje HP kvůli výsledkům testů. Měření a návrhy piš zvlášť (`vystupy/MERENI.md`).
- `data/Bitva.json`, `data/Rozvrzeni.json`, `data/Profil.json` jsou bajtové kopie předání – needitovat (otisk SHA-256).
- `predani/` a `stary_prototyp/` mají `.gdignore` – nejsou součástí hry. Starý prototyp nemazat.
- Nesdílej nic s externími službami.

## Architektura

- `scripts/core/` – `data.gd` (načtení, validace, profil HP přes `scripts/balance/Profile.gd`), `route.gd` (osa cesty), `battle.gd` (jediný vlastník stavu, pevný krok 1/60 s, příkazy → {ok, reason}, události). Žádná závislost na scénách.
- `scripts/measure/` – `recorder.gd` (události → CSV řádky), `report.gd` (ZIP archiv), `strategy.gd` (kontrolní strategie).
- `scripts/view/` – `main.gd` (řízení, vstup, menu), `battle_view.gd` (vrstvy, Y-řazení, animace), `figures.gd` (zástupná kresba), `art.gd` (registr ID + manifest), `hud.gd` (UI v CanvasLayer, skin z art/ui), `actor.gd`. Grafika G: `art/` (manifest.json, dekorace.json).
- `tests/` – `benchmark.gd`, `acceptance.gd` (T01–T16), `screens.gd` (snímky + test kliknutí), `art_list.gd`; `tests/reference/` = Cile.json, Vlny.csv, hlavičky CSV (gdignore).

## Ověření po změně

```
godot --headless --path . --import
godot --headless --path . --script res://tests/benchmark.gd -- --suite smoke          # rychlé
godot --headless --path . --script res://tests/benchmark.gd -- --suite verification   # 288 partií
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/screens.gd -- /tmp/snimky
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/screens.gd -- /tmp/snimky 720
godot --headless --path . --script res://tests/acceptance.gd -- --write-qa             # T07 čte výsledky kliknutí ze screens.gd, T16 archiv z verification
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/video.gd -- /tmp/video 8   # krátký záznam 1×
```

GDScript: u hodnot ze slovníků nepoužívej `:=` (chyba „Cannot infer the type“), piš explicitní typ.
