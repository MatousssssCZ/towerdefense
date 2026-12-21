# Zadání pro Claude Design: Bramblewatch – vizuální návrh hry

## 1. O hře

**Bramblewatch** je malá tower defense hra pro PC (Windows), mapa **„U jabloně“**. Je v češtině.

- Pohled je shora s lehkým nadhledem, jako u stolní hry. Jedna mapa 1920 × 1080 s jednou klikatou cestou zleva doprava.
- Nepřátelé jdou po cestě. Hráč na **6 parcelách** staví budovy, které je zastaví dřív, než dojdou na pravý okraj.
- Hráč začíná s **20 životy a 300 zlatými**. Zlato dostává jen za zabité nepřátele. Bitva má **10 vln**.
- Hra je vyvinutá v Godotu 4.8 a funguje. Grafiku do ní zapojuje Claude Code.

**Cíl tohoto zadání:** navrhni ucelený vizuální systém a všechny důležité obrazovky a prvky hry tak, aby z návrhu šly vyrobit herní obrázky. Nezačínáš od nuly: přikládám snímky současného stavu. Současný styl můžeš vylepšit, sjednotit a doplnit, ale drž se zvoleného směru (viz bod 3).

## 2. Přiložené podklady

| Soubor | Co ukazuje |
|---|---|
| `ref_bitva_1080p_s_ui.png` | současná hra během 6. vlny, s ovládáním |
| `ref_podklad_cesta_parcely.png` | prázdná mapa s cestou a parcelami |
| `ref_nakupni_menu.png` | výběr budovy na volné parcele |
| `ref_zatezovy_test.png` | hodně nepřátel najednou |
| `ref_menu.png`, `ref_pauza.png`, `ref_vysledek_won.png` | hlavní menu, pauza, výhra |
| `ref_budovy.png` | všechny budovy ve 3 stupních |
| `ref_postavy.png` | všechny postavy a jejich stavy |

## 3. Výtvarný směr (neměnit)

- **Teplá pohádková venkovská krajina**: letní louka, zlaté obilí, mlýn, jabloň, dřevěné ploty.
- **Malované 2D**: měkké tvary, tmavě hnědý obrys, teplé světlo zleví shora.
- **Český lidový motiv**: modrotisk (tmavě modrá s bílými květy), malované květy na trámech, došky.
- **Strany konfliktu:**
  - Obránci jsou **modří a zlatí**, s kulatým štítem s bílou květinou.
  - Útočníci jsou **červení**: banditi v kápích, obrněnci se sekerou, šedí vlci.
- **Žádná krev, žádné násilí navíc.** Ladění je přátelské, pro každý věk.
- **Barevná paleta současné hry** (smí se doladit):

| Název | Barva | Použití |
|---|---|---|
| Inkoust | #30251E | obrysy, hlavní text |
| Smetana | #FDE4A8 | panely, světlý text na tmavém |
| Med | #F09E27 | zvýraznění, zlato |
| Kaštan | #93491F | dřevo, zlato v textu |
| Modrotisk | #475E89 | obránci, výběr |
| Cihlová | #AC3927 | nepřátelé, nebezpečí, životy |
| Oliva | #877A33 | tráva ve stínu |
| Písek | #DDB77B | cesta |

## 4. Technické mantinely (důležité pro převod do hry)

- **Obrazovka:** návrh dělej pro 1920 × 1080. Hra se zmenšuje i na 1280 × 720, takže **nejmenší písmo 20 px** (v 1080p) a klikací plochy **nejméně 56 px vysoké**.
- **Horní panel:** výška nejvýš **96 px**. **Dolní panel:** výška **132 px** (y 948–1080). Mezi nimi je volná mapa a nic jiného do ní trvale nezasahuje.
- **Textury bez napečeného textu.** Panely a tlačítka musí jít roztahovat jako devítidílný rám (okraj **16 px**). Texty a čísla vykresluje hra.
- **Čeština:** písmo musí mít háčky a čárky (Ě, ř, š, ž, ý, ů). Navrhni hlavní písmo a nadpisové písmo s volnou licencí (např. z Google Fonts).
- **Herní objekty** jsou samostatné PNG s průhledností, kreslené zboku nebo čelem k hráči, každý s **kotvou** (bod, kterým stojí na zemi):

| Druh | Plátno | Kotva |
|---|---|---|
| Budova | 192 × 192 | (96, 168) |
| Postava | 96 × 96 | (48, 76) |

  - Postavy se kreslí z profilu s pohybem doprava; doleva je hra zrcadlí.
- **Stíny jsou zvlášť**, ne v obrázku. Cesta je hotová vrstva mapy a nesmí se kreslit podruhé.
- **Čitelnost na mapě:** postava má na obrazovce asi 40–60 px. Musí být poznat na první pohled, i když jich jde 20 v hloučku.

## 5. Herní obsah (skutečná čísla, neměnit)

**Budovy** (každá má stupně I, II, III; vylepšení se kupuje):

| Budova | Cena I / II / III | Co dělá | Dosah |
|---|---|---|---|
| Střelecká věž | 70 / 90 / 135 zl. | rychlé šípy, poškození 12 / 21 / 34 | 285 px |
| Mág | 100 / 125 / 170 zl. | magie ignoruje zbroj, 43 / 76 / 122 | 285 px |
| Katapult | 120 / 150 / 200 zl. | kámen zasáhne plochu 85 px, 38 / 68 / 108 | 310 px |
| Kasárna | 80 / 100 / 150 zl. | 3 vojáci zastaví nepřátele na cestě; životy vojáka 80 / 120 / 175, oživení za 8 s | 300 px |

Prodej vrací 70 % vložených peněz. Věže mají volbu cíle: **První, Poslední, Nejsilnější, Nejbližší**. U kasáren lze kliknutím na cestu přesunout stanoviště vojáků.

**Nepřátelé:**

| Nepřítel | Životy | Rychlost | Zvláštnost | Odměna |
|---|---|---|---|---|
| Bandita | 100 | střední | základní pěšák | 7 zl. |
| Vlk | 65 | rychlý | slabý, ale hbitý | 6 zl. |
| Obrněnec | 260 | pomalý | 55 % zbroj, průnik stojí 2 životy | 15 zl. |

**Obtížnost:** Lehká, Normální, Těžká.

## 6. Co navrhnout

### A. Vizuální systém (styleguide)

- Paleta s rolemi (pozadí, text, akce, nebezpečí, neaktivní) a kontrast textu nejméně 4,5 : 1.
- Písma a velikosti: nadpis, hodnota (životy, zlato), běžný text, drobný text.
- **Tlačítko ve všech stavech:** běžné, najeté myší, stisknuté, vybrané, zakázané, nebezpečné (prodej). Velké, střední a ikonové.
- Panel, okno dialogu, odznak, popisek, ukazatel životů (nepřítel červený, voják modrý).
- **Sada ikon** (stejný styl, 56 × 56): život, zlato, vlna, rychlost 1×/2×, pauza, pokračovat, menu, zavřít, vylepšit, prodat, cíl, stanoviště (prapor), výhra, prohra, zbroj, dosah, poškození, rychlost útoku, zámek.

### B. Obrazovky (1920 × 1080, se skutečnými českými texty)

1. **Hlavní menu:**
   - Název hry „Bramblewatch“ a podnadpis „U jabloně“ (vhodné je logo).
   - Výběr obtížnosti Lehká / Normální / Těžká, tlačítko **Hrát**.
   - Malé tlačítko „Vývojář…“, které se otevírá do skryté sekce.
2. **Bitva – příprava:**
   - Horní panel: Životy 20, Zlato 300, Vlna 0 / 10, Rychlost, Pauza, Menu.
   - Dolní panel: nápověda a velké tlačítko „Spustit vlnu 1“ s náhledem vlny („Vlna 1: 6× bandita“).
3. **Nákupní menu u volné parcely:**
   - 4 budovy s miniaturou, cenou a dosahem.
   - Zakázaný stav „chybí 34 zl.“.
   - Na mapě kruh dosahu při najetí myší.
4. **Vybraná věž:**
   - Název se stupněm („Mág II · parcela 04“) a statistiky.
   - Volba cíle (vybraná je zvýrazněná), „Vylepšit na III – 170 zl.“, „Prodat za 157 zl.“.
   - Varianta pro nejvyšší stupeň.
5. **Vybraná kasárna:**
   - Stav tří vojáků (životy nebo „padlý, 3,5 s“).
   - Tlačítko „Přesunout stanoviště“.
   - Režim přesunu: zelený kruh = lze, červený = mimo dosah.
6. **Bitva během vlny:**
   - „Vlna 6 běží“, „Zbývá příchodů 4, na mapě 13“.
   - Plovoucí „+7“ zlata u zabitého nepřítele a „−1 život“ u průniku.
   - Varianta pro Rychlost 2×.
7. **Pauza:** ztmavená mapa, okno „Pauza“ s tlačítky Pokračovat, Restart bitvy, Výběr obtížnosti.
8. **Potvrzení:** „Restartovat bitvu?“ s tlačítky Ano / Ne a varováním, že se rozehraná bitva ukončí.
9. **Výhra a prohra:** „Vítězství!“ / „Prohra“, zbývající životy, číslo vlny, tlačítka Hrát znovu a Výběr obtížnosti.
10. **Upozornění a chyby:**
    - Krátká hláška („Chybí 20 zl.“, „Mimo dosah kasáren“).
    - Varovný pruh pod horním panelem.

### C. Herní prvky (tabule s návrhy)

- **Budovy:** 4 typy × 3 stupně. Stupeň musí být poznat i bez čísla: přibývá zdobení, kov a prapor. Jeden klíčový snímek výstřelu u každého typu.
- **Postavy:** strážný, bandita, obrněnec, vlk, každý ve stavech klid, pohyb, útok, zásah, pád. Stačí klíčové pózy; plynulé animace se domalují později.
- **Střely a efekty:** šíp, magická střela, kámen, dopad kamene, magický zásah, prach při prodeji, jiskry při stavbě.
- **Mapové prvky:** volná parcela (musí být jasně klikatelná), výběr parcely, kruh dosahu, stín, prapor u konce cesty. Dekorace: jabloň, strašák, keř, kameny, houby, ostružiny, plot, motýl.

### D. Prototyp (pokud to jde)

Klikací prototyp základní smyčky: menu → příprava → klik na parcelu → nákup → výběr věže → pauza → výhra. Logika nemusí fungovat, jde o tok obrazovek a stavy tlačítek.

## 7. Co nenavrhovat a neměnit

- Žádné nové budovy, nepřátele, ceny, statistiky, vlny ani další mapy. Herní čísla jsou pevná.
- Zatím bez hrdinů, kouzel, obchodu, kampaně, zvuku a nastavení. Hra je verze 0.1.
- Žádné prvky, které napodobují konkrétní existující hru (její postavy, logo nebo vzhled).
- Neumisťuj ovládání do mapy mimo horní a dolní panel. Výjimka jsou kruhy, výběr a plovoucí čísla.

## 8. Co chci dostat zpět

1. **Styleguide:** paleta s hex kódy, písma (název a odkaz na licenci), velikosti, rozestupy, rádiusy.
2. **Obrazovky** z bodu 6B jako PNG 1920 × 1080. U hlavní bitvy navíc náhled v 1280 × 720.
3. **Komponenty a ikony** jako samostatné průhledné PNG, ideálně i SVG. U roztažitelných rámů uveď okraj devítidílného dělení.
4. **Tabule herních prvků** z bodu 6C s uvedeným plátnem a kotvou.
5. **Krátký popis rozhodnutí:** co ses rozhodl změnit oproti současnému stavu a proč (čitelnost, kontrast, hierarchie).

Názvy souborů piš malými písmeny, bez mezer a diakritiky, ideálně podle ID hry (např. `bw_button.png`, `bw_icon_coin.png`, `bw_archer_t2.png`, `bw_bandit_walk_01.png`). Výsledek předám Claude Code, který ho zapojí do hry a ověří, že se průběh bitev nezměnil.
