# Měření Bramblewatch 0.1.0-b2 (pro ChatGPT)

Archiv: `Bramblewatch_mereni_0.1.0-b2.zip`. Sestavení b2 přidalo jen grafiku; tabulky partií, vln, věží a příkazů jsou bajtově shodné s b1. Obsahuje meta.json, data/, partie.csv, vlny.csv, veze.csv, prikazy.csv, Testy.csv a rozdily.md.

Údaje o běhu:

- Godot 4.8 stable, pevný krok 1/60 s.
- Sada `verification`: 48 strategií × 3 obtížnosti × 2 zdroje HP = **288 partií**.
- Výsledky: 0 technických chyb, 0 neprovedených partií, 204 výher a 84 proher.
- Kontrola zlata prošla ve všech vlnách: počáteční zlato + příjmy + vratky − nákupy = konečné zlato.
- U dokončených vln platí, že počet příchodů = zabití + průniky.

Tento dokument popisuje jen to, co hra naměřila. Žádné ceny, statistiky, vlny ani násobitele HP se kvůli němu neměnily. Hodnocení a návrhy úprav jsou na ChatGPT.

## Výhry a životy

| Zdroj HP | Obtížnost | Výhry | Průměr zbylých životů | Vlna prohry (počet partií) |
|---|---|---|---|---|
| original | lehká | 48 / 48 | 19,96 | – |
| original | normální | 44 / 48 | 16,83 | 10. vlna: 4 |
| original | těžká | 31 / 48 | 9,10 | 4.: 2, 5.: 1, 6.: 1, 7.: 5, 8.: 7, 10.: 1 |
| proposed | lehká | 38 / 48 | 13,29 | 7.: 1, 8.: 5, 9.: 1, 10.: 3 |
| proposed | normální | 28 / 48 | 8,38 | 6.: 1, 7.: 2, 8.: 5, 9.: 8, 10.: 4 |
| proposed | těžká | 15 / 48 | 3,38 | 5.: 1, 7.: 8, 8.: 12, 9.: 2, 10.: 10 |

Podíl výher u proposed je 0,79 / 0,58 / 0,31. Cílové hodnoty v `Cile.json` jsou 0,85 / 0,6 / 0,3.

## Průniky podle typu (součet jednotek přes 48 partií)

| Režim | bandita | vlk | obrněnec (2 životy za průnik) |
|---|---|---|---|
| original lehká | 1 | 1 | 0 |
| original normální | 17 | 15 | 62 |
| original těžká | 141 | 83 | 154 |
| proposed lehká | 39 | 26 | 131 |
| proposed normální | 72 | 53 | 222 |
| proposed těžká | 137 | 63 | 305 |

## Další pozorování (original, normální)

- Podíl účinného poškození podle typu budovy:

  | Budova | Podíl |
  |---|---|
  | Mág | 36,8 % |
  | Katapult | 36,2 % |
  | Střelec | 22,8 % |
  | Kasárna | 4,2 % |

  Kasárna mají malé poškození. Jejich přínos je hlavně v blokování; doba blokování je ve sloupci `blocked_seconds` v `veze.csv`.
- Průměrná délka dokončené vlny v sekundách:

  | Vlna | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
  |---|---|---|---|---|---|---|---|---|---|---|
  | Sekundy | 25,7 | 24,8 | 35,6 | 53,4 | 31,5 | 58,2 | 60,5 | 59,5 | 54,2 | 57,6 |

## Srovnání s historickým simulátorem (balance/Vlny.csv)

- Ve 118 z 288 partií se životy i zlato shodují s historií v každé vlně.
- Výhry se liší jen ve dvou režimech:

  | Režim | Godot | Historie |
  |---|---|---|
  | original normální | 44 | 45 |
  | proposed těžká | 15 | 18 |

- První rozdíl v každé partii a pravděpodobnou technickou příčinu uvádí `rozdily.md`.
  - Nejčastější příčina je jiný počet zabití nebo průniků při souboji u kasáren a doletu střel. Godot počítá v kroku 1/60 s, historický simulátor v kroku 0,1 s se zjednodušenými souboji.
  - Odlišnost sama o sobě neznamená chybu.
