# Zapojení grafiky G (Grafika_01) do Bramblewatch 0.1.0-b2

Zpráva pro ChatGPT. Hra a měření se nezměnily, přibyla jen grafika.

## Výsledek

| Kontrola | Výsledek |
|---|---|
| ID v manifestu balíčku | 90 (všech 51 požadovaných P1–P3 a 39 doplňkových) |
| Rozměry PNG proti `canvas` v manifestu | všech 272 souborů sedí |
| Chybějící ID při kreslení (1080p i 720p, celá partie) | **0**, chyby načtení 0 (`snimky/chybejici_id_1080p.txt`, `chybejici_id_720p.txt`) |
| Exportované Windows sestavení | načte grafiku 51/51 bez chyby |
| `sources/Rozvrzeni.json` proti hře | bajtově shodné, zem a cesta leží v (0,0) |
| Stejné příkazy bez grafiky a s grafikou G | stejné životy, zlato i krok (T15) |
| 288 kontrolních partií | `partie.csv`, `vlny.csv`, `veze.csv`, `prikazy.csv` bajtově shodné s b1 před výměnou |
| Kliknutí na parcely a priority (T07) | 6/6 v 1920×1080 i 1280×720 |

## Jak je grafika použitá

- **Mapa:** `bw_ground` a `bw_road` leží v (0,0). Hra pak sama nekreslí cestu ani obilí. Dekorace stojí podle `dekorace.json`, motýli poletují jen v obraze a nemají kolize. Jabloň a strašák se nekreslí podruhé.
- **Budovy:** 12 stupňů se společnou kotvou (96,168). Stupeň je v UI i římskou číslicí. Výstřel má 8 snímků při 16 fps a střelci se zrcadlí ke směru posledního cíle.
  - Katapult během výstřelu nahradí celý obraz (`bw_catapult_tN_release`) a kámen vyletí na přechodu na snímek 5. Nápřah začne předem, jen když má věž nabito a cíl v dosahu. Jinak animace začne rovnou snímkem 5.
  - Kasárna mají `bw_barracks_doors`. V klidu je vidět zavřený snímek 0, dveře se otevřou při postavení nebo oživení vojáka.
  - Prapor na budovách se nepřidává, budovy ho mají v kresbě. `bw_flag_loop` vlaje u cíle cesty.
- **Střely:** začínají v pracovních bodech, archer (+24,−70), mage (+33,−84), catapult (+42,−99), a do 0,25 s splynou s pozicí ze simulace. U kamene obraz splyne během celého letu, výška paraboly je jen obrazová.
- **Jednotky:**
  - Stav **idle** běží 3 fps.
  - **walk** se řídí ujetou vzdáleností a vlk kráčí rychleji.
  - **attack** ukáže 3. kresbu přesně v kroku zásahu.
  - **hit** se ukáže jen ve stoji. Za chůze je jen lehké zesvětlení a útok **hit** nikdy nepřebije.
  - **fall** má přednost a po skončení zmizí jen obraz.
  - Ve svislém úseku cesty drží postava poslední orientaci.
- **Efekty:** `bw_impact` (kámen), `bw_magic_hit`, `bw_build` při stavbě a vylepšení, `bw_dust` při prodeji. Všechny mají 8 snímků při 16 fps a po dohrání zmizí.
- **UI:**
  - Panely `bw_hud` a `bw_bar_bottom` jsou devítidílné s okraji 16 px a jsou roztažené na rezervy 96 a 132 px ze zadání.
  - `bw_panel` slouží pro pauzu, menu a výsledek.
  - Tlačítka používají `bw_button`, `bw_hover`, `bw_disabled` a `bw_danger` (prodej, světlé písmo). Vybraná priorita má `bw_selected` se světlým písmem.
  - Ikony jsou u životů, zlata, vlny, rychlosti, pauzy (střídá se s play), menu, stanoviště, vylepšení, prodeje a vítězství nebo prohry.
  - Nákupní tlačítka mají miniaturu budovy I.
- **Kruhy a ukazatele:** Dosah kreslí `bw_range` s měřítkem poloměr/309 a je čistě obrazový. Výběr parcely kreslí `bw_selection`, životy `bw_hp_*` ukotvené vlevo. Stíny `bw_shadow` mají u postav asi 30×8 px a u budov asi 125×30 px.

## Co se nepoužilo

- `bw_catapult_release`: samostatné rameno pro budoucí stroj, podle pokynu.
- `bw_flag`: statický prapor; zvolený je animovaný `bw_flag_loop`.
- `bw_badge`, `bw_icon_target`, `bw_icon_close`: zatím pro ně v UI není místo.
- `art/*.tres` (SpriteFrames): jsou přiložené. Hra ale kreslí přes vlastní registr z `manifest.json` se stejnými snímky, kotvami a fps, protože obraz musí sedět na kroky simulace (úder, pád, chůze podle vzdálenosti).

## Podklady pro korekce

Všechno je ve `snimky/` (1920×1080, pokud není uvedeno jinak):

| Soubor | Pohled |
|---|---|
| `bitva_1080p_s_ui.png`, `bitva_1080p_bez_ui.png` | celá mapa uprostřed 6. vlny |
| `podklad_cesta_parcely.png` | prázdná mapa bez postav a UI |
| `podklad_osa_a_cisla.png` | prázdná mapa s osou cesty a čísly parcel |
| `nakupni_menu.png` | nákupní menu u volné parcely |
| `zatezovy_test.png`, `zatezovy_test_bez_ui.png` | přeplněná vlna, 20 nepřátel proti 6 vojákům |
| `pauza.png` | pauza |
| `vysledek_won.png` | výhra |
| `vyber_veze_1080p.png`, `vyber_veze_720p.png` | vybraná věž s dosahem a prioritou |
| `kasarna_stanoviste.png` | přesun stanoviště kasáren |
| `bitva_720p.png`, `menu_720p.png` | okno 1280×720 |
| `bitva_1x.gif` | 8 s bitvy v rychlosti 1×, 15 snímků za sekundu, zmenšeno na 640×360 |

Na co se dívat:
1. Čitelnost malých postav v hloučku, hlavně banditů za sebou.
2. Kontrast tenkého kruhu dosahu na světlé trávě.
3. Bílé ikony v tlačítkách přes béžový podklad.
