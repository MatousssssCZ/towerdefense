# Bramblewatch | Zadání pro Claude Code

**Předání 1.2 • první hratelná verze 0.1 • U jabloně • Godot 4.8, GDScript, Windows x64**

## 1. Tvůj úkol

Jsi hlavní programátor hry Bramblewatch. Vytvoř spustitelný projekt, v němž lze od výběru obtížnosti dohrát celou první mapu, vyhrát, prohrát a začít znovu. Kód napiš do pracovního adresáře. Po každé etapě spusť dostupné kontroly, oprav vlastní chyby a pokračuj. Samotný plán, výpis kódu v chatu ani ukázková animace nejsou dokončením úkolu.

| Kdo | Odpovědnost |
|---|---|
| Matouš | Vlastník produktu, rozhoduje o herních mechanikách a schvaluje vizuál. Předá výsledky mezi nástroji. Nepředpokládej znalost programování. |
| Claude Code | Architektura, implementace, dočasná grafika, import finálních podkladů, řízení animací, testy, měření, opravy chyb, sestavení hry. |
| ChatGPT | Výtvarná podoba G, dodání grafických podkladů, vyhodnocení záznamů, návrhy úprav cen, statistik a průběhu vln. |

Nečekej na hotové obrázky. Připrav čitelné zástupné objekty a celý funkční průchod. Neměň ceny, statistiky, vlny ani zvolené výtvarné směřování kvůli výsledku testu. Při odchylce nejdřív prověř kód. Měření a případný návrh změny napiš zvlášť. Neodesílej soubory externím službám. Všechny výsledky předej lokálně.

## 2. První kroky a autorita podkladů

1. Prohlédni stávající soubory, lokální instrukce, stav Gitu a instalaci Godotu. Zjisti skutečnou verzi enginu a dostupnost exportních šablon. Zachovej práci uživatele. Nepřepisuj existující projekt novým prázdným projektem.
2. Pokud tu není herní projekt, založ jej v podsložce `game/`. Pokud existuje, použij jeho kořen. Samostatný nástroj Bramblewatch Balance není herní projekt. Herní cesty níže začínají `res://`. Neimportuj celou složku referencí do distribuované hry.
3. Nejdřív spusť z kořene balíčku `godot --headless --script data/Kontrola.gd`. Na Windows použij dostupnou cestu k verzi Godot s konzolí. Bez dostupného enginu pokračuj v implementaci a v závěru přesně vymez neprovedené zkoušky.
4. Výchozí zdroje zkopíruj do herního adresáře `res://data/` beze změny obsahu. Jde o `data/Bitva.json`, `data/Rozvrzeni.json` a pro porovnání `balance/Profil.json`. Během hry čti pouze jednu aktivní kopii. Neměň soubory předání.
5. Herní čísla a pořadí skupin určuje Bitva.json, geometrii Rozvrzeni.json, rozsah této verze a rozhodnutí o sporných bodech tento text. Referencí stylu je spodní panel G v art/Reference.png. PDF v art/ doplňuje pokyny ke kresbě. Koncept.png ukazuje atmosféru, nikoli topologii cesty nebo hodnoty UI. Historické výsledky v balance/ jsou měření jiného simulátoru.

**Mimo 0.1** zůstávají specializace, XP, výběr schopností, osádky, hrdinové, trní, zvonice, kampaň, audio produkce, Steam, vlastní editory a plná grafická sada. Navrhni kód rozšiřitelně. Osm specializací a XP patří do dalšího milníku. Automat na losování symbolů je trvale vyřazen. Obranné budovy se kupují za herní zlato.

## 3. Architektura a postup

Preferuj malý počet jasně odpovědných modulů. Názvy tříd jsou doporučení. Odděl stav bitvy od scén, kresby a vstupu. Stejná logika musí pohánět hraní i dávkový test. Grafické uzly, signály snímků animace ani zpoždění vykreslování nesmějí ovlivnit výsledek.

| Část | Odpovědnost a hranice |
|---|---|
| Data a validace | Načti a ověř typy, odkazy, délky polí, kladné intervaly, cenu a dosah. Chybná hlavní data vypiš s cestou k poli. Vadný volitelný profil bezpečně odmítni. |
| Stav bitvy | Jediný vlastník času, stavu, životů, zlata, ID, plánovaných příchodů a výsledku. Zpracuj příkazy a vrať události pro zobrazení. |
| Mapa | Osa trasy, kumulativní délky, převod postupu na souřadnice, projekce bodu, parcely, detekce cíle. |
| Boj | Výběr cíle, střely, zadržení vojáky, zásahy, smrt, odměny. Odkazy na odstraněné entity řeš pomocí ID. |
| Prezentace | Scéna mapy, vstup, animace, HUD, menu a výsledek. Zobrazuje autoritativní stav. |
| Měření | Odebírá události, zapisuje záznam. Běh bez kresby přijímá stejné nákupní příkazy jako hráč. |

### Pořadí práce

- **M1 — cesta.** Základ projektu, volba obtížnosti, mapa a šest parcel, první nepřítel, ztráta života, pauza, restart. Ověř celý průchod bez obrany.
- **M2 — obrana.** Transakce, střelec, mág, katapult, priority, střely a brnění. Ověř ekonomiku a různé typy zásahu.
- **M3 — boj.** Kasárna, tři obránci, návraty a všechny vlny. Ověř plnou výhru i prohru s dočasnou grafikou.
- **M4 — prezentace.** Zástupné animace, načítání manifestu, UI v obou rozlišeních a export podkladů pro grafiku.
- **M5 — měření a předání.** Dávkové testy, obě sady obtížností, protokol, český návod a Windows export, pokud jsou šablony. Při nedostupném exportu předej spustitelné zdroje a postup exportu.

Průběžně aktualizuj `STAV.md` se splněnými body, verzí, chybami a nejbližším krokem. Pokud je nutné práci přerušit, musí být možné navázat bez opakovaného plánování.

## 4. Hráčská smyčka

České menu → volba Lehká / Normální / Těžká → příprava → vlna → mezivlnová příprava → konec. Výchozí je Normální. Automatické přepínání při ruční hře nezapínej. Příprava a mezivlny nemají odpočet. Na startu je 20 životů, 300 zlata a šest volných parcel. Využij `initial`. Pole `preview` je jen pro samostatnou výtvarnou zkoušku.

- Tlačítko Spustit vlnu přijme jeden příkaz v přípravě. Dvojklik nesmí duplikovat nepřátele. Ve vlně se staví, prodává i vylepšuje. Nezaváděj bonus za dřívější start.
- Levé tlačítko vybírá parcelu a příkazy, pravé nebo Esc zavře nabídku či zruší umístění stanoviště. Bez otevřené nabídky Esc otevře pauzu. Mezerník pozastaví nebo obnoví boj. Režimy 1× a 2× mění jen počet kroků za reálný čas. Při pauze lze číst statistiky, nelze měnit boj.
- Po posledním naplánovaném příchodu a odstranění všech aktivních útočníků ukonči vlnu. Prázdná mezera mezi skupinami není konec. Odstraň střely, doplň mužstvo na stanovišti, obnov připravenost útoků. Životy, zlato, věže, priority a stanoviště zůstávají.
- Nula životů znamená okamžitou prohru i při konci desáté vlny. Jinak po vyčištění desáté vlny vítězství. Zobraz výsledek, zbývající životy a vlnu. Nabídni restart a návrat do menu. Restart probíhající bitvy vyžaduje potvrzení, zachová vybranou obtížnost a zdroj dat, odstraní staré události, střely, vazby a časovače, vrátí 1×.

## 5. Mapa, vlny a čas

Použij virtuální prostor 1920 × 1080, fixní kameru a zachování stran s okraji. Vstup mapuj na herní souřadnice i při změně velikosti. Cestu kresli jako pás šířky 88 px se zaoblenými okraji. Pohyb počítej po přesné lomené ose `road_center`, nikoliv po jiné vyhlazené křivce. Začíná mimo obraz. Na posledním úseku započítej průnik už při dosažení x = 1920. Nevyžaduj dojití do posledního bodu za hranou.

Použij pevný krok 1/60 s. Časy ukládej jako celočíselné kroky. U každé skupiny se jednotka i od nuly objeví v čase start + i × gap od začátku vlny. Časy převáděj z absolutního rozvrhu, ne řetězením zaokrouhlených prodlev. Při shodě rozhodne index skupiny v JSON a index uvnitř skupiny. ID přiřazuj deterministicky v pořadí vzniku. Očekávej 6, 9, 13, 10, 18, 19, 22, 29, 34 a 48 protivníků. Celkem 208 a nejvýše 1 667 zlata z odměn.

Doporučené pořadí kroku pro řešení souběhů zachovej ve všech režimech. Příkazy a příchody → vazby vojáků → naplánované zásahy včetně dopadů → úmrtí a odměny → dosažené průniky a prohra → kontrola konce vlny → nové výstřely a pohyb do dalšího kroku. Cíl označený po předchozím pohybu jako příchozí k výstupu už neblokuj. Zásah padající ve stejném kroku jako průnik má přednost. Již existující protivník se nikdy nevyhodnotí dvakrát.

## 6. Stavba a boj

Ceny I, II, III jsou jednotlivé platby, nikoliv součty. Hodnoty níže slouží ke kontrole vstupů. Zdrojem za běhu je JSON.

| Věž | Platby | Síla I, II, III | Interval | Dosah |
|---|---|---|---|---|
| Střelec | 70, 90, 135 | 12, 21, 34 | 0,65 s | 285 |
| Mág | 100, 125, 170 | 43, 76, 122 | 1,45 s | 285 |
| Katapult | 120, 150, 200 | 38, 68, 108 | 2,4 s | 310 |
| Kasárna | 80, 100, 150 | 5, 9, 15 za vojáka | 1,2 s | 300 |

- Před transakcí ověř stav hry, očekávaný stupeň, platnost parcely a peníze. Selhání nemá vedlejší účinky. Úspěch aktualizuje stav právě jednou. Prodej vrací dolů zaokrouhlených 70 % vloženého zlata. Použij celočíselnou aritmetiku, aby např. 70 % ze 300 vyšlo 210. Přesun vyžaduje prodej.
- Věž na začátku střílí ihned po získání cíle. Měř od paty stavby k patě nepřítele včetně hranice. První a Poslední podle největšího a nejmenšího postupu, Nejsilnější podle aktuálních HP, Nejbližší podle vzdálenosti. Při shodě nižší ID. Výchozí První. Změna ani upgrade neresetuje interval.
- Šíp 640 px/s a magie 480 px/s sledují cíl mimo dosah, po jeho smrti či průniku končí bez nového cíle. Katapult po 0,55 s zasáhne jednou všechny živé nepřátele do 85 px včetně od původního cílového bodu. Po prodeji střela pokračuje s uloženou silou a identitou původní věže.
- Mág zbroj ignoruje. Ostatní způsobí max(1, zaokrouhlení síly × (1 − zbroj)), půlky nahoru. Souběžné zásahy sečti před rozhodnutím o smrti. Omezení pro statistiky aplikuj v pořadí ID zdrojů, součet účinného poškození nesmí převýšit zbývající HP. Jen jedna odměna za zabití. Průnik ubírá pouze životy dle leak.

### Kasárna

Tři vojáci mají po 80 / 120 / 175 HP dle stupně. Bez zbroje. Nejbližší bod cesty je výchozí stanoviště. Nový klik promítni na osu, mimo 300 px od budovy odmítni. U rovnocenných projekcí vezmi dřívější úsek. Nedovol stanoviště mimo viditelnou část mapy. Při přípravě umísti vojáky přímo, v boji při nákupu a obnově běží od dveří 160 px/s.

Jeden volný voják se na stanovišti váže na jediného volného nepřítele do 42 px. Vybírá nejdále postupujícího, shodu řeší nižší ID. Souběh více obránců rozhoduje číslo parcely a vojáka. Ostatní nepřátelé procházejí. První úder obou přijde nejdříve za 0,2 s a až po případném předchozím intervalu. Další údery podle dat. Oboustranná smrt je možná. Padlý se po 8 s objeví u dveří a běží zpět. Přesun uvolní vazby, přeživší přeběhnou přímo, do příchodu neblokují. Vylepšení zachová poměr zdraví živých (minimálně 1 HP) a čas obnovy padlých. Prodej odstraní mužstvo a obnovy. Uvolnění útočníci pokračují z původního místa.

## 7. Jak převezmeš grafiku od ChatGPT

Připrav jediný registr objektů podle ID z art/Podklady.csv. V 0.1 používej P1–P3, řádky 0.2 vynech. V art/Manifest.example.json je návrh dat pro statický obraz a sekvenci. Odkazy jsou ilustrační, cílové PNG zatím nejsou vytvořené. Zdrojové reference nikdy nevkládej do hry jako hotový interaktivní level. Číselné popisky UI budou živé.

- Odděl zem, cestu, dekorace, kontaktní stíny, postavy a stavby řazené podle Y u paty, střely, krátké efekty a UI v CanvasLayer. Dočasně kresli cestu z dat. Po dodání obrazu cesty nevykresluj druhou přes něj. Ladicí překryv ukáže osu, čísla parcel, dosahy, kotvy, blokovací kruhy a cílovou čáru.
- Plátna při 1× mají 192 × 192 px s bodem (96,168) u budov a 96 × 96 px s bodem (48,76) u jednotek. Zdroj PNG s alfou, sRGB, společná kotva po celou sekvenci. Respektuj odchylku v manifestu. V Godotu zajisti dostupnost importovaných textur také v exportu. Při chybějícím objektu použij čitelnou náhradu a jednou zapiš ID do přehledu. Žádné pády kvůli neexistujícím souborům při načítání skriptů.
- Hráč musí poznat všechny typy a stupně i podle tvaru a značek. Modrý kulatý štít obránce, špičatá kápě bandity, nízký vlk a široký obrněnec. Panel nahoře do 102 px pro životy, zlato, vlnu, rychlost a pauzu. Dolních 132 px pro kontextové ovládání. Zobraz cenu, důvod nedostupnosti a zvýraznění výběru. Číselné hodnoty bez XP a bez kouzel. Pod panelem nesmí být aktivní proklik do mapy.
- Zajisti stavy idle, walk, attack, hit, fall pro všechny čtyři jednotky včetně stráže. Výchozí délky jsou 4, 8, 6, 2 a 6 kreseb při 12 fps, u klidu lze držet pózy. Nápřah a výstřel slaď se simulačním časem. Kresba nebude sama udělovat zásah. Reakce na zásah nepřeruší útok, pád okamžitě vyřadí cíl z logiky. Pauza zastaví i animace boje. Rozliš vypuštění šípu, kouzla a kamene, otevírání dveří a pohyb praporu. Dokud není kresba, předveď pohyb pomocí oddělených částí jednoduchých postav a zbraní.
- Udělej samostatný výtvarný náhled podle preview a test zatížení s 20 protivníky a šesti vojáky. Tyto režimy vyluč z měření. Vrať PNG snímky v 1920 × 1080 s UI i bez něj, snímek 1280 × 720, samostatný čistý podklad cest a parcel bez jednotek pro grafika a seznam chybějících ID s požadovaným rozměrem, kotvou, počtem snímků a směrem. Pokud render nelze spustit, dodej funkci pro pořízení snímků v lokální vývojové verzi a přesný postup.

## 8. Obtížnost a měření pro ChatGPT

Implementuj dva jednoznačně oddělené zdroje počátečního HP. **Výchozí pro první ověření hry je original.** Ve vývojovém menu dovol výběr proposed. Při zahájení zmraz zvolenou konfiguraci až do výsledku.

- original používá pouze difficulty_hp z Bitva.json (0,8 / 1 / 1,25). Každý nepřítel při vzniku dostane zaokrouhlené základní HP × příslušný násobitel, nejméně 1.
- proposed nahrazuje násobitel hodnotou hp_by_wave pro režim a index vlna minus 1. Násobitele nekombinuj. Použij přiložený balance/Profile.gd nebo kompatibilní adaptér. Ověř approved, počet vln, konečné hodnoty, rozsah 0,4 až 3 a pořadí obtížností. Fingerprint je SHA-256 textu Bitva.json následovaného bez oddělovače textem Rozvrzeni.json. Zachovej UTF-8 bez BOM a LF. Při neshodě použij original s viditelným varováním. Takový běh nikdy neoznač jako platný proposed. Neplatný profil nesmí zablokovat hru v original.
- Volitelný režim Auto v Profile.gd není třetí sada dat. Pro benchmark vždy vypnuto. Adaptaci mezi partiemi lze integrovat později. Nepouštěj kalibraci během hraní. Neupravuj kód hry tak, aby dosáhl konkrétního procenta vítězství.

### Reprodukovatelná dávka

Přidej skript spustitelný z kořene herního projektu příkazem `godot --headless --path . --script res://tests/benchmark.gd -- --suite verification`. Návod uprav podle skutečného spouštění na Windows. Sadu balance/Cile.json využij pouze v testovacích nástrojích. Pro rychlý režim smoke spusť první tři kontrolní strategie ve všech šesti kombinacích. Plná sada má 48 strategií × 3 obtížnosti × 2 zdroje = 288 partií. Původních 896 simulací zahrnovalo i ladění, zde je záměrem ověření. Training a verification neslučuj.

Každá položka je trojice [rozmístění, nákupy, silný_mág]. Šest znaků zleva určuje typ na parcelách 01–06. A = archer, M = mage, B = barracks, C = catapult. Číslice v dlouhém řetězci znamená postavit nebo povýšit na daném místě. Začni od první číslice a při každé přípravě pokračuj od uloženého kurzoru, dokud stačí zlato. Nedostupnou položku nepřeskakuj. Žádné nákupy během vlny, prodeje nebo přesuny. Silný_mág = true nastaví všem mágům Nejsilnější, ostatní útočí na Prvního. Kasárna použijí nejbližší bod. První kontrolní sestava MCBMAA koupí na 03 kasárna, na 02 katapult a na 01 mága. Zbývá 0 zlata.

Zrychluj vynecháním vykreslování a čekání na reálný čas. Neměň krok. Každá partie začíná čistým stavem. Omez vlnu na 600 simulačních sekund, překročení označ jako technickou chybu. Každá chyba ukončí testovací příkaz nenulovým kódem a zachová dílčí protokol. Vykazuj i neprovedené partie.

### Co musí jít vyexportovat jedním příkazem

Připrav lokální archiv `Bramblewatch_mereni_<build>.zip` v user://reports/ včetně příkazu nebo vývojového tlačítka pro otevření složky. Nepřidávej osobní identifikátory ani absolutní cesty. Formát UTF-8, CSV se středníkem, desetinná tečka, stabilní hlavičky z qa/*.header.csv. Při nedostupném zápisu oznam chybu. Následující obsah předávám ChatGPT k vyhodnocení.

| Výstup | Obsah |
|---|---|
| meta.json | Verze hry a Godotu, identifikátor sestavení, čas UTC, mapa, krok, případný seed, zdroj dat, otisky, požadované a dokončené počty, chyby. |
| data/ | Přesné použité soubory Bitva.json, Rozvrzeni.json, Profil.json a Cile.json. |
| partie.csv | Jeden řádek na pokus. ID strategie V01–V48 podle pořadí v verification. Jedinečné run_id napříč režimy. Výsledek win, loss, abandoned nebo error. U lidské hry strategy_id = human. |
| vlny.csv | Jedna položka za každou skutečně zahájenou vlnu včetně nedokončené. Čas v simulovaných sekundách. Nákupy z přípravy přiřaď následující vlně. Ztráta životů je rozdíl stavu, počet průniků je samostatný. |
| veze.csv | Jedna položka na instanci věže a vlnu, včetně prodaných. Rozliš novou věž na stejné parcele. Poškození vojáků přičti kasárnám. Sleduj účinné poškození a dobu blokování v součtu přes vojáky. |
| prikazy.csv | Seřazené vstupy s číslem kroku a pořadím uvnitř kroku pro reprodukci. Ulož nákup, změnu cíle, stanoviště, prodej, start vlny, pauzu a restart. |
| Testy.csv, rozdily.md | Výsledky skutečně provedených testů, chyby a srovnání s historickým simulátorem. |

Ověř převod počáteční zlato + příjmy + vratky − nákupy = konečné zlato. Při dokončené vlně musí počet příchozích odpovídat součtu zabití a průniků. V nedokončené eviduj i přeživší. Nevyplňuj neodehrané vlny nulami. Srovnej s balance/Vlny.csv podle sestavy, plánu, priority, režimu a vlny. Uveď první rozdíl v životech nebo penězích a možnou technickou příčinu. Historický simulátor používá krok 0,1 s a zjednodušené souboje. Odlišnost sama o sobě neznamená chybu. Finální interpretaci balancu a doporučení změn předává ChatGPT.

## 9. Přejímka a závěrečné předání

Proveď scénáře T01 až T08 podle strany 13 manuálu. Rozšíření T09–T16 je v qa/Doplnky.md. Eviduj každou variantu v kopii qa/Testy.csv. Automatické testy mají při selhání vrátit nenulový kód. Ruční kontrolu nikdy neoznač za splněnou na základě pouhého spuštění bez obrazu.

Odevzdej zdrojový projekt s project.godot, stručný český návod pro uživatele bez znalosti kódu, testovací archiv, požadavky na grafiku, výsledky testů a samostatný Windows export, pokud jej lze sestavit. Ověř, že sestavení skutečně obsahuje datové JSON a dokáže načíst level. Uveď zvlášť, zda se podařil export a zda byl spuštěn na Windows. Nezabaluj lokální cache .godot, přístupové údaje ani nesouvisející soubory.

Na závěr napiš česky, co lze hrát, jak to spustím, co prošlo kontrolou, co zůstává provizorní a kde je archiv pro ChatGPT. Nedeklaruj hotovou komerční hru. Úspěchem milníku je ověřitelný průchod první mapou s vyměnitelnou grafikou a opakovatelným měřením.
