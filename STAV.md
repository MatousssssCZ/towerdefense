# STAV – Bramblewatch 0.1 „U jabloně“

**Verze:** 0.1.0, sestavení `0.1.0-b1` · **Engine:** Godot 4.8 stable (official 6b1d9928d), GDScript, Compatibility renderer
**Zadání:** `predani/Bramblewatch_zadani_pro_Claude.md` (Předání 1.2) · **Data:** `data/` = bajtové kopie `predani/data/Bitva.json`, `predani/data/Rozvrzeni.json`, `predani/balance/Profil.json` (otisk 3cd768a4… sedí)

## Milníky

| Milník | Stav | Ověření |
|---|---|---|
| M1 cesta | hotovo | `predani/data/Kontrola.gd`: 0 chyb. Hra bez obrany (T09): po 1. vlně 14, po 2. vlně 5 životů, ve 3. prohra. Pauza, restart a obtížnost (T01, T06, T08). |
| M2 obrana | hotovo | transakce (T02, T14), zbroj (T03), střely (T11), priority (T07 kliknutím) |
| M3 boj | hotovo | kasárna, blokování (T04), souběhy (T10), výhra i prohra (T06), všech 10 vln |
| M4 prezentace | hotovo (zástupná grafika) | animované náhrady z oddělených částí, registr a manifest (T15), UI v 1280×720 i 1920×1080 (T07), snímky ve `vystupy/snimky/`, požadavky na grafiku ve `vystupy/POZADAVKY_GRAFIKA.csv` |
| M5 měření a předání | hotovo | 288 partií bez chyby (T16), archiv `vystupy/Bramblewatch_mereni_0.1.0-b1.zip`, český návod `NAVOD.md`, Windows export |

## Kontroly (poslední běh)

```
godot --headless --script predani/data/Kontrola.gd                       # 0 chyb, 208 jednotek, 1667 zl.
godot --headless --path . --script res://tests/benchmark.gd -- --suite verification   # 288/288, 0 chyb, ~4 min
godot --headless --path . --script res://tests/acceptance.gd -- --write-qa           # T01–T16: 18/18 řádků splněno
xvfb-run godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/screens.gd -- <složka>
xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720  --script res://tests/screens.gd -- <složka> 720
godot --headless --path . --script res://tests/art_list.gd -- vystupy/POZADAVKY_GRAFIKA.csv   # registr = Podklady.csv P1–P3 (51 ID)
godot --headless --path . --export-release "Windows Desktop" build/windows/Bramblewatch.exe
godot --headless --main-pack build/windows/Bramblewatch.pck -- --selftest            # sestavení načte data a dohraje partii
```

- Windows export: **sestaven** (šablony 4.8). `.pck` obsahuje `data/*.json` a `art/manifest.json`. Samokontrola z exportovaného `.pck` dohrála partii (normální, proposed: výhra, 15 životů).
- **Na Windows spuštěn nebyl.** Spouštění a kliknutí byla ověřena v Linuxu: Xvfb, OpenGL a simulovaná myš.
- Ruční hraní člověkem: zatím ne. Obraz zkontrolován na snímcích.

## Výsledek měření (verification, 48 strategií)

| Zdroj / obtížnost | Výhry |
|---|---|
| original lehká / normální / těžká | 48 / 44 / 31 |
| proposed lehká / normální / těžká | 38 / 28 / 15 |

Interpretace a návrhy balancu patří ChatGPT. Ceny, statistiky, vlny ani zdroje HP nebyly měněny. Shrnutí je ve `vystupy/MERENI.md`.

## Rozhodnutí ve sporných bodech (vratná)

- **Výstřel:** střela startuje 64 px nad patou věže (`Battle.LAUNCH_OFFSET`), naváděná střela míří na patu cíle. Dosah se měří pata–pata.
- **Vojáci na stanovišti:** tři pozice kolem bodu na ose (posun 0 / −16 px podél cesty a ±22 px do strany). Vazba se měří od pozice vojáka (42 px).
- **Konec vlny:** „doplň mužstvo“ znamená, že padlí ožijí na stanovišti a všichni mají plné HP. Připravenost útoků věží i vojáků se vynuluje.
- **Průnik:** nepřítel, který po pohybu dosáhl x = 1920, se už neblokuje ani nevybírá jako cíl. Zásah, který už k němu letí, má v dalším kroku přednost.
- **Příkazy v přípravě** se provedou okamžitě a zapíšou se s číslem příštího simulačního kroku. Ve vlně se provádějí mezi kroky.
- **Pauza** je příkaz bitvy (zapisuje se). **Rychlost** je jen zobrazení a nezapisuje se. Restart se do záznamu partie zapíše jako `restart` a partie dostane výsledek `abandoned`.
- **Zobrazení:** nepřátelé jdou přesně po ose, bez bočních pruhů. Krok animace chůze se odvozuje z ujeté vzdálenosti, aby postavy neklouzaly. Snímek útoku se odvozuje z času úderu v simulaci.
- **Lidské partie** se exportují z vývojářského menu jako `Bramblewatch_mereni_0.1.0-b1-hra.zip` (strategy_id = human).
- **Původní prototyp** „Pohraniční vesnice“ je ve `stary_prototyp/` (Godot ho ignoruje) a v historii gitu jako commit 155a038 (značku se na GitHub nahrát nepodařilo, server ji odmítl).

## Chyby nalezené a opravené během práce

- Dolní panel skrýval a znovu ukazoval tlačítka každý snímek, takže klik na prioritu se ztratil. Viditelnost se teď mění jen při změně (odhalil to test kliknutí T07).
- Myš se převádí přes `make_input_local`, aby výběr parcel seděl i v okně 1280×720.
- Pole obilí mělo neplatný polygon (chyba triangulace). Opraveno.
- CSV v `tests/reference` a `qa/` Godot importoval jako překlady. Složky teď mají `.gdignore`.

## Provizorní / mimo 0.1

- Veškerá grafika je zástupná: v manifestu zatím chybí všech 51 ID.
- Bez zvuku, specializací, XP, hrdinů a kampaně (podle zadání).
- Měření lidských partií funguje, ale ve srovnání s historickým simulátorem se hodnotí jen dávka.

## Nejbližší krok

1. Matouš si hru vyzkouší na Windows a zapíše dojmy, hlavně zda jsou čitelné jednotky, dosahy a ovládání.
2. ChatGPT vyhodnotí `vystupy/Bramblewatch_mereni_0.1.0-b1.zip` a dodá P1 grafiku (`bw_archer_t1`, `bw_bandit_idle`, `bw_guard_idle`, `bw_ground_test`, `bw_road_test`).
3. Integrace grafiky podle `art/README.md`, potom znovu snímky a T15.
