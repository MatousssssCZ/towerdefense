# Pohraniční vesnice – prototyp M1: postup pro Windows

## Nejrychlejší: hotová hra pro Windows

1. Na GitHubu otevři soubor [`hra/PohranicniVesnice-Windows.zip`](hra/PohranicniVesnice-Windows.zip) a vpravo klikni na **Download raw file** (šipka dolů).
2. Rozbal ZIP (pravým tlačítkem → *Extrahovat vše*) a spusť `PohranicniVesnice.exe`.
3. Pokud Windows ukáže „Systém Windows ochránil váš počítač“, klikni na **Další informace → Přesto spustit**. Hra není podepsaná, proto to varování.

## Spuštění v Godotu (pro úpravy)

1. Stáhni projekt: na stránce repozitáře na GitHubu klikni na zelené tlačítko **Code → Download ZIP** a rozbal ho, třeba do `Dokumenty\towerdefense`.
2. Stáhni **Godot 4.7.2** (standardní verze, ne .NET) z godotengine.org. Je to jeden `.exe`, nic se neinstaluje.
3. Spusť Godot, v Project Manageru zvol **Import** a vyber soubor `project.godot` z rozbalené složky. Pak **Import & Edit**.
4. Stiskni **F5**, nebo trojúhelník ▶ vpravo nahoře. Začni na obtížnosti **Normální**.

## Ovládání

| Akce | Jak |
|---|---|
| Postavit | klik na volné stavební místo (pískový ovál) → jedna ze 4 budov (najetí = popis a dosah) |
| Prodat / cíl střelby | klik na postavenou budovu → Prodat, nebo Cíl: první / nejsilnější |
| Přesunout vlajku kasáren | klik na modrou vlajku (nebo menu kasáren → Přesunout vlajku) → klik v kruhu dosahu |
| Spustit vlnu | tlačítko nahoře nebo **Enter** |
| Ohnivý úder | tlačítko nebo **F**, pak klik na cestu (jednou za vlnu) |
| Pauza | tlačítko nebo **mezerník**. Stavět a prodávat jde i v pauze. |
| Rychlost 1× / 2× | tlačítko nebo **Tab** |
| Zrušit | pravé tlačítko myši nebo **Esc** |

## Editor mapy

V úvodní nabídce (výběr obtížnosti) klikni na **Editor mapy**.

| Akce | Jak |
|---|---|
| Posunout místo nebo bod trasy | režim **1 Posun**, chytit a táhnout (s **Ctrl** se přichytává na mřížku 10 px) |
| Přidat stavební místo | režim **2 + Místo**, klik |
| Přidat bod trasy | režim **3 + Bod trasy**, klik u trasy (vloží se do nejbližšího úseku), klik za koncem trasu prodlouží |
| Smazat | pravé tlačítko na místě nebo bodu |
| Šířka cesty | **Cesta -** / **Cesta +** (jen pro kontrolu, že místa nejsou na cestě, a míření Ohnivého úderu) |
| Název místa | vyber místo a přepiš název dole |
| Uložit | **Uložit** (nebo Ctrl+S), **Hrát** uloží a spustí hru |

- Trasa jde od bodu **Start** (může být mimo obrazovku) přes číslované body do bodu **Brána**. Kdo dojde do Brány, bere životy.
- Bílý kruh kolem vybraného místa ukazuje dosah střelecké věže (128 px).
- Zaškrtávátko **Cedule**: vypnuté = místa jsou namalovaná přímo v obrázku mapy (současná mapa). Zapnuté = na prázdných místech se kreslí cedule s kladivem. Hodí se pro mapu bez namalovaných míst, nebo když místo posuneš mimo ovál.
- Editor upozorní, když místo zasahuje do cesty, překrývá se s jiným nebo je mimo obrazovku.
- **Kam se ukládá:**
  - Při spuštění z Godotu (F5) se mapa zapíše přímo do projektu, do `data/map.json`.
  - V hotové hře (.exe) se uloží do tvého profilu Windows (`%APPDATA%\Godot\app_userdata\Pohraniční vesnice – Tower Defense (prototyp)\map.json`) a má přednost před výchozí mapou.
  - Tlačítko **Výchozí mapa** tvou úpravu smaže a vrátí původní mapu.

## Co M1 obsahuje

- Mapa: tvoje grafika (`assets/map/mapa.jpg`), klikatá lesní cesta zleva doprava k praporcům. Trasu jsem obtáhl přímo podle obrázku.
- **18 stavebních míst**: všechny pískové ovály namalované na mapě, automaticky nalezené v obrázku.
- Grafika: tvoje sprity budov. Voják a ork mají **animace chůze a útoku** z tvých GIFů (`assets/sprites/*_walk.png`, `*_attack.png`, popis v `animace.json`).
  - Úder animace sedí přesně na okamžik zásahu. Rychlost útoku řídí `attack_interval` z dat.
  - Rychlejší nepřítel dělá rychlejší kroky. Postava, která stojí, ukazuje první snímek chůze.
  - Pauza animace zastaví, 2× je zrychlí.
  - Běžec a obr zatím nemají vlastní obrázek. Používají orka v jiné velikosti a barvě (běžec menší a nažloutlý, obr větší a fialový), včetně jeho animací.
- 4 budovy: střelecká věž, magická věž, dílna (plošné bomby), kasárna (3 vojáci, vlajka).
- 8 ručně spouštěných vln s náhledem počtů a pořadí, 3 obtížnosti (volí se před hrou, změna = nová partie), Ohnivý úder, pauza, 1×/2×, prodej, nápověda, výhra a prohra se souhrnem.
- Na konci souhrn: zlato před každou vlnou, nákupy, první únik a doba boje při 1×. Hra se zeptá, co zkusíš příště.

## Rozhodnutí, která jsem zvolil sám (vše vratné, čísla jsou v `data/`)

- **18 míst místo 6 ze zadání**: tolik oválů je na tvé mapě. Ubrat nebo přidat je jde v Editoru mapy.
- Mezi skupinami ve vlně je 4 s (z poznámky v BALANCE.json, uloženo jako `group_gap`).
- Další vlnu jde spustit až po dočištění předchozí. Odměna +35 zl přijde po dočištění.
- Ohnivý úder je k dispozici od spuštění vlny do jejího konce. Nepoužitý propadne.
- Vlajka kasáren kliknutá mimo dosah se posune na okraj dosahu. Po přesunu vojáci pustí své cíle a jdou k vlajce.
- Voják zadrží nepřítele do 60 px od vlajky. Nepřítel se zastaví, jakmile ho voják „zabere“.
- **Hloučky.** Nepřátelé ze skupiny vybíhají po třech naráz a běží vedle sebe v šířce cesty. Další hlouček vyrazí po intervalu × 3, takže počty i délka vlny zůstávají jako v zadání. Velikost hloučku je `tuning.pack_size` v `data/balance.json` (1 = po jednom jako dřív). Jednotlivá skupina ve vlně může mít jako 4. číslo vlastní velikost hloučku, např. `[12, "ork", 2.5, 4]`. Šířku rozestupu určuje `tuning.lane_spread`.
- **Dosah kasáren je 150 místo 100 ze zadání** (zvětšeno o 50 % na tvůj pokyn). Je to `rally_range` v `data/balance.json`.
- **Vojáci si pomáhají.** Voják bez vlastního nepřítele se přidá k souboji kamaráda ze stejných kasáren, ale nepřítele dál drží jen jeden. Bez toho voják (50 HP, 4 poškození/s) prohrál souboj jeden na jednoho s orkem (45 HP, 5 poškození/s) a kasárna nikoho nezastavila. Pravidlo „každý zadrží jednoho“ platí dál.
- Cíl „nejsilnější“ = nejvyšší max. HP (návrh ze zadání).
- Doplňková čísla mimo zadání jsou v `data/balance.json` → `tuning`.

## Ověření (provedeno v cloudu, Godot 4.7.2)

- Import a spuštění bez chyb.
- **59 kontrol pravidel** podle TEST.md (`tools/rules_test.gd`): všechny OK.
- **14 kontrol editoru mapy** (`tools/editor_test.gd`): přesun, přidání a mazání, uložení a načtení ve hře, obnova výchozí mapy. Všechny OK.
- **Bot** (`tools/autoplay.gd`) odehrál 8 vln, 4 sestavy × 3 obtížnosti. Účet zlata sedí ve všech hrách. Bez obrany hráč prohraje ve vlně 2.

| Sestava | Lehká | Normální | Těžká |
|---|---|---|---|
| střelci | výhra, 20 životů, 6:17 | výhra, 20, 6:45 | výhra, 20, 7:44 |
| kasárna + magie | výhra, 19, 8:37 | výhra, 14, 9:37 | výhra, 12, 10:50 |
| kasárna + dílna | výhra, 20, 8:13 | výhra, 20, 9:27 | výhra, 20, 11:23 |
| mix | výhra, 20, 6:53 | výhra, 20, 7:31 | výhra, 20, 8:12 |

Bot staví na místa seřazená podle toho, kolik cesty pokrývají, a postupně zaplní všech 18.

(čas = doba boje při 1×)

## K posouzení (ekonomika M1, na tvou zpětnou vazbu čeká M2)

- S 18 místy se zlato utratí skoro celé. Zbude 0–220 zl před vlnou a na konci 150–600 zl.
- Cesta je kratší a klikatá, takže věž pokryje víc úseků. **Samí střelci vyhrají všechno bez ztráty života** a boj trvá jen 6,5–8 minut. Zadání chce 10–15 minut.
- Hra je celkově spíš lehká. Do M2 navrhuju ubrat míst nebo zvýšit počty nepřátel. Rozhodnutí je na tobě, až si to zahraješ.
- **Rukou to zatím nikdo nehrál.** Zahraj si a napiš, jak ti sedí ceny, tempo a obtížnost.

## Export

`export_presets.cfg` obsahuje Windows i Web. Oba exporty jsem v cloudu vyzkoušel. Webová verze běží v Chromiu a načte data. Sám exportuješ v Godotu takto: *Editor → Manage Export Templates → Download*, pak *Project → Export*.
