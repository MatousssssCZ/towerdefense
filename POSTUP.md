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
| Postavit | klik na kamenné místo s červeným křížkem → jedna ze 4 budov (najetí = popis a dosah) |
| Prodat / cíl střelby | klik na postavenou budovu → Prodat, nebo Cíl: první / nejsilnější |
| Přesunout vlajku kasáren | klik na modrou vlajku (nebo menu kasáren → Přesunout vlajku) → klik v kruhu dosahu |
| Spustit vlnu | tlačítko nahoře nebo **Enter** |
| Ohnivý úder | tlačítko nebo **F**, pak klik na cestu (jednou za vlnu) |
| Pauza | tlačítko nebo **mezerník**. Stavět a prodávat jde i v pauze. |
| Rychlost 1× / 2× | tlačítko nebo **Tab** |
| Zrušit | pravé tlačítko myši nebo **Esc** |

## Co M1 obsahuje

- Mapa: cesta ve tvaru S, vstup vlevo nahoře, brána vpravo dole, **8 stavebních míst** podle tvých červených křížků:
  2 v horním průchodu, 2 u 1. zatáčky, 1 mezi zatáčkami (dosáhne na oba úseky), 2 u 2. zatáčky, 1 v dolním průchodu na východě.
- 4 budovy: střelecká věž, magická věž, dílna (plošné bomby), kasárna (3 vojáci, vlajka).
- 8 ručně spouštěných vln s náhledem počtů a pořadí, 3 obtížnosti (volí se před hrou, změna = nová partie), Ohnivý úder, pauza, 1×/2×, prodej, nápověda, výhra a prohra se souhrnem.
- Na konci souhrn: zlato před každou vlnou, nákupy, první únik a doba boje při 1×. Hra se zeptá, co zkusíš příště.

## Rozhodnutí, která jsem zvolil sám (vše vratné, čísla jsou v `data/`)

- **8 míst místo 6** (tvůj pokyn). Místo u brány ze zadání jsem zrušil, protože tam nebyl křížek. Vrátit ho jde přidáním řádku do `data/map.json`.
- Mezi skupinami ve vlně je 4 s (z poznámky v BALANCE.json, uloženo jako `group_gap`).
- Další vlnu jde spustit až po dočištění předchozí. Odměna +35 zl přijde po dočištění.
- Ohnivý úder je k dispozici od spuštění vlny do jejího konce. Nepoužitý propadne.
- Vlajka kasáren kliknutá mimo dosah se posune na okraj dosahu. Po přesunu vojáci pustí své cíle a jdou k vlajce.
- Voják zadrží nepřítele do 60 px od vlajky. Nepřítel se zastaví, jakmile ho voják „zabere“.
- Cíl „nejsilnější“ = nejvyšší max. HP (návrh ze zadání).
- Doplňková čísla mimo zadání jsou v `data/balance.json` → `tuning`.

## Ověření (provedeno v cloudu, Godot 4.7.2)

- Import a spuštění bez chyb.
- **57 kontrol pravidel** podle TEST.md (`tools/rules_test.gd`): všechny OK.
- **Bot** (`tools/autoplay.gd`) odehrál 8 vln, 4 sestavy × 3 obtížnosti. Účet zlata sedí ve všech hrách. Bez obrany hráč prohraje ve vlně 2.

| Sestava | Lehká | Normální | Těžká |
|---|---|---|---|
| střelci | výhra, 20 životů, 7:54 | výhra, 20, 8:47 | výhra, 20, 9:41 |
| kasárna + magie | výhra, 17, 8:28 | výhra, 8, 9:21 | výhra, 8, 10:00 |
| kasárna + dílna | výhra, 16, 9:16 | výhra, 8, 10:45 | výhra, 5, 12:10 |
| mix | výhra, 20, 7:48 | výhra, 20, 9:01 | výhra, 20, 10:36 |

(čas = doba boje při 1×)

## K posouzení (ekonomika M1, na tvou zpětnou vazbu čeká M2)

- S 8 místy má bot všechno postavené zhruba ve vlně 4–5. Před dalšími vlnami mu pak zůstává **600–870 zl nevyužitých** a na konci 1 000–1 250 zl. V M2 tohle zlato spotřebují vylepšení.
- Boj trvá 8–12 minut při 1×, zadání chce 10–15. Hra je spíš lehčí: bot vyhrál i na Těžké.
- **Rukou to zatím nikdo nehrál.** Zahraj si a napiš, jak ti sedí ceny, tempo a obtížnost.

## Export

`export_presets.cfg` obsahuje Windows i Web. Oba exporty jsem v cloudu vyzkoušel. Webová verze běží v Chromiu a načte data. Sám exportuješ v Godotu takto: *Editor → Manage Export Templates → Download*, pak *Project → Export*.
