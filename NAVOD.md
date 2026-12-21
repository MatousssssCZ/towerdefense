# Bramblewatch 0.1: návod pro Matouše

Tohle je první hratelná verze mapy **U jabloně**, teď už s **grafikou od ChatGPT** (balíček Grafika_01): mapa, budovy, animované postavy, střely, efekty a české UI. Hotová komerční hra to není.

## Co lze hrát

- Menu s výběrem obtížnosti: Lehká, Normální (výchozí) a Těžká.
- Jedna mapa s jednou cestou, 6 parcelami pro stavbu a 10 vlnami nepřátel (bandita, vlk, obrněnec).
- Čtyři budovy, každá má 3 stupně:
  - Střelecká věž
  - Mág (ignoruje zbroj)
  - Katapult (zasáhne plochu)
  - Kasárna se 3 vojáky, kteří zastaví nepřátele na cestě
- Na startu máš 20 životů a 300 zlatých. Zlato se získává jen zabíjením nepřátel.
- Vyhraješ, když přežiješ 10. vlnu. Prohraješ, když ti dojdou životy. Potom můžeš hrát znovu nebo se vrátit do menu.

## Jak hru spustím na Windows

1. Na GitHubu otevři repozitář `MatousssssCZ/towerdefense`.
2. Přejdi do složky **`vystupy`** a klikni na soubor **`Bramblewatch-0.1.0-b2-Windows.zip`**. Vpravo nahoře klikni na **Download** (ikona šipky dolů).
3. ZIP rozbal, například na plochu: pravé tlačítko myši, **Extrahovat vše**.
4. Ve složce poklepej na **`Bramblewatch.exe`**. Soubor `Bramblewatch.pck` musí ležet ve stejné složce.
5. Windows může ukázat modré okno „Systém Windows ochránil váš počítač“. Klikni na **Další informace** a potom na **Přesto spustit**. Hra není digitálně podepsaná, proto to hlásí.

## Ovládání

| Akce | Jak |
|---|---|
| Postavit věž | Klikni levým tlačítkem na volnou parcelu (hliněný ovál s kolíky). Dole vyber budovu. Když najedeš myší na tlačítko, ukáže se dosah. |
| Vylepšit, prodat, cíl | Klikni na postavenou věž. Dole uvidíš statistiky a tlačítka **Vylepšit**, **Prodat** a **Cíl: První / Poslední / Nejsilnější / Nejbližší**. |
| Přesun vojáků | Klikni na kasárna, pak na **Přesunout stanoviště** a nakonec na cestu (nejvýš 300 px od kasáren). Zelený kruh znamená, že místo jde použít. |
| Spustit vlnu | Tlačítko vpravo dole. Mezi vlnami čas stojí. |
| Zavřít nabídku | Pravé tlačítko myši nebo Esc |
| Pauza | Mezerník. Esc, když není otevřená žádná nabídka, otevře menu pauzy s restartem. |
| Rychlost | Tlačítko **Rychlost 1× / 2×** nahoře |
| Ladicí překryv | F3 ukáže osu cesty, čísla parcel, dosahy a cílovou čáru. |

Stavět, prodávat a vylepšovat můžeš i během vlny. V pauze si statistiky přečteš, ale nic nezměníš.

## Vývojářské menu (pro měření a grafiku)

V hlavním menu klikni na **Vývojář…**:

- **Zdroj HP: original / proposed.** `original` jsou životy nepřátel přesně podle zadání. `proposed` je návrh od ChatGPT (soubor `Profil.json`). Když návrh k datům nesedí, hra použije `original` a nahoře ukáže varování.
- **Výtvarný náhled** postaví budovy podle návrhu rozmístění z výtvarného zadání. **Zátěžový test** pustí 20 nepřátel proti 6 vojákům. Ani jeden z těchto režimů se nezapočítává do měření.
- **Exportovat měření** uloží tvoje odehrané partie do archivu `Bramblewatch_mereni_0.1.0-b2-hra.zip`.
- **Otevřít složku měření** otevře složku s archivy. Na Windows je to `%APPDATA%\Bramblewatch\reports`.
- **Seznam chybějící grafiky** uloží do stejné složky soubor `chybejici_grafika.csv`.

## Co předat ChatGPT

Všechno je v repozitáři ve složce **`vystupy`**:

| Soubor | Co to je |
|---|---|
| `Bramblewatch_mereni_0.1.0-b2.zip` | Archiv měření: 288 automaticky odehraných partií, vlny, věže, příkazy, testy a srovnání s historickým simulátorem. Archiv slouží k vyhodnocení balancu; do Godotu se neimportuje. |
| `MERENI.md` | Stručné shrnutí výsledků měření. Žádné změny balancu nejsou provedené. |
| `GRAFIKA_INTEGRACE.md` | Zpráva pro ChatGPT o zapojení grafiky: co se použilo, co ne, co chybí (nic) a na co se při korekcích podívat |
| `snimky/` | Snímky v 1920 × 1080 a 1280 × 720: celá mapa, prázdná mapa, nákupní menu, přeplněná vlna, pauza, výhra, výběr věže, kasárna. `bitva_1x.gif` je 8 s bitvy v normální rychlosti. |
| `POZADAVKY_GRAFIKA.csv` | Seznam všech 51 grafických ID (P1–P3) s rozměrem plátna, kotvou, počtem snímků a směrem. Všech 51 je dodáno. |
| `../qa/Testy.csv` | Vyplněné výsledky přejímacích testů T01–T16 |

## Jak přidat obrázky od ChatGPT

Postup je popsaný v `art/README.md`. Zkráceně: PNG soubory se uloží do složky `art/` a do `art/manifest.json` se zapíše jejich ID. Hra je pak použije místo zástupné kresby. Když nějaké ID chybí, hra dál kreslí náhradu a nespadne.

## Kde je původní prototyp „Pohraniční vesnice“

Nic se nesmazalo. Celý starý projekt, včetně tvé grafiky a editoru mapy, je ve složce `stary_prototyp/`. V historii na GitHubu je také uložený jako commit `155a038`.

## Pro pokročilé: měření znovu na vlastním počítači

1. Stáhni si Godot 4.8 pro Windows: na godotengine.org zvol verzi *Standard*.
2. Stáhni celý repozitář: na GitHubu klikni na zelené tlačítko **Code** a pak **Download ZIP**. ZIP rozbal.
3. Ve složce projektu otevři příkazový řádek: do adresního řádku Průzkumníka napiš `cmd` a stiskni Enter.
4. Spusť:

   ```
   "C:\cesta\k\Godot_v4.8-stable_win64_console.exe" --headless --path . --script res://tests/benchmark.gd -- --suite verification
   ```

   Výpočet trvá zhruba 4 minuty. Archiv se uloží do `%APPDATA%\Bramblewatch\reports`.

Rychlá zkouška, která odehraje jen 18 partií, se spustí stejně, jen místo `verification` napiš `smoke`.
