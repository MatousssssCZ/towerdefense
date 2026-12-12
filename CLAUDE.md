# Práce pro Claude Code

Zadání je ve složce `zadani/` (START.md, CLAUDE.md, DESIGN.md, TEST.md, BALANCE.json). Původní pokyny:

> Přečti DESIGN.md, BALANCE.json a TEST.md. Vytvoř Godot 4 projekt v GDScriptu s Compatibility rendererem. 2D originální statické zástupné tvary, české UI, bez externích závislostí. Windows primární, web export stejného projektu pro sdílení testu, pokud jsou dostupné šablony. Zjisti verzi Godotu. Nastavení čísel drž v datech.
> M1 dodá kompletní mapu s osmi vlnami a čtyřmi základními budovami. Interně ověř nejprve jednu vlnu a pokračuj do celé mapy. Implementuj M2 až po zadání uživatele a zpětné vazbě k ekonomice M1. U drobností zvol vratné řešení a popiš ho. Ověř import, spuštění a checklist. Pokud Godot či šablony chybí, jasně popiš, co zůstává k ověření, a postup spuštění.

## Stav

- M1 hotová (Godot 4.7.2). Mapa = grafika od uživatele s 18 namalovanými stavebními místy (`sites_in_background`). Vojáci si pomáhají (volný voják útočí na cíl kamaráda, drží ho dál jeden).
- M2 (vylepšení, specializace) **nezačínat**, dokud uživatel nedá zpětnou vazbu k ekonomice M1.

## Struktura

- `data/balance.json` – čísla ze zadání + `group_gap` a sekce `tuning` (rychlosti střel, dosah zásahu vojáků…).
- `data/map.json` – cesta, stavební místa a pozadí. Upravuje se v herním editoru (`scenes/editor.tscn`, `scripts/map_editor.gd`); `user://map.json` má přednost.
- `assets/` – grafika od uživatele (pozadí mapy, sprity). Animace vojáka a orka: pásy snímků + assets/sprites/animace.json (Cfg.draw_anim, snímek útoku z attack_cd). Běžec a obr = obarvený ork. Zdrojové obrázky se krájí skriptem mimo repo (alfa kanál, ořez).
- `scripts/game.gd` – logika; simulace běží přes `tick(dt)` (pauza = nevolá se, 2× = dvojnásobné dt).
- `scripts/hud.gd` – celé UI v kódu. Ostatní skripty: nepřítel, budova, voják, střela, efekt, config.

## Ověření (vždy po změně)

```
godot --headless --path . --import
godot --headless --path . -s tools/rules_test.gd     # kontroly pravidel, musí být 0 chyb
godot --headless --path . -s tools/autoplay.gd       # bot: všechny sestavy × obtížnosti, účet zlata
godot --headless --path . -s tools/editor_test.gd    # editor mapy
xvfb-run godot --path . --rendering-driver opengl3 -s tools/screenshot.gd -- <složka>   # snímky okna
```
