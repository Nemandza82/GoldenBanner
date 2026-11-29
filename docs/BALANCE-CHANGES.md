# Izmene balansa (posle BALANCE-AUDIT-2)

Spisak svake promenjene vrednosti: staro → novo, i zašto. Polazna analiza je
[BALANCE-AUDIT-2.md](BALANCE-AUDIT-2.md), a odluke korisnika su u [PLAN.md](PLAN.md) („Balans“).
Rad ide u tri koraka: A (pravila igre, prve brojke), B (merenje), C (podešavanje brojki u
većim paketima, merenje posle svakog paketa).

## Korak A: pravila igre (prve brojke)

### Bossovi
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| Pobeda na mapi sa bossom | sve jazbine | sve jazbine **i** boss: jazbina bossa ne prima štetu dok je boss živ (ili dok još nije izašao) | odluka korisnika: boss je obavezan cilj |
| Nagrada za jazbinu bossa | heroji idu na jazbinu | nagrada na jazbini vodi heroje na bossa | da bi bot i heroji imali jasan cilj |
| Zlato bossa | `gold_reward × (1 + 0,5 × (nivo − 1))` (zmaj Lv8 = 9000g) | fiksno `gold_reward` (300-500, zmaj 2000) | „nema 9000g“ |
| XP bossa | 10 × nivo, samo ubici | `XP_BOSS_PER_LEVEL` 100 × nivo, svima u 450 px | boss XP je bitan za nivoe |
| XP jazbine | 150 | 150 × `lair_level` | jače jazbine više uče |
| Nivo bossa (kampanja) | svi Lv1, zmaj Lv8 | Bone Abbot 2, Wolf King 3, Bandit Lord 3, Bog Mother 4, zmaj Lv8 sa sopstvenim brojkama | nivo prema težini mape |
| Zmaj u finalu | 465 HP, 16,5 štete | 2400 HP, 28 štete (`boss_stats` u `kings_rest.gd`) | finale mora biti vrhunac |
| Nivo bossa (random mape) | 1 (zmaj 28/30) | po težini: Easy 2, Normal 3, Hard 5, Expert 7, Extra Hard 9 (`BOSS_LEVEL_BY_DIFFICULTY`); zmaj na Extra Hard i dalje 30 | |
| Bounty na čudovištu | vraćao se riznici i kad ga je heroj uzeo (greška) | vraća se samo ako ga niko nije uzeo | dupla isplata |

### Zgrade i ekonomija
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| Pijaca | neograničeno | jedna po gradu (`"limit": 1`) | odluka korisnika |
| Kula | uvek 150g | +50% za svaku sledeću (`"cost_growth": 0.5`: 150, 230, 300, ...) | odluka korisnika |
| `BUILD_DEN_CLEARANCE` | 260 | 320 | domet kule Lv3 (300) ne sme da dohvati jazbinu |
| Uslov za zamak | „N zgrada, 1 na Lv2“ (ispune ga kule) | kule se ne broje, zgrada na Lv2 mora biti gilda | tier je odluka, ne niz kula |
| Kapacitet srednjih gilda (Ranger, Monk, Priestess) | 3/3/4/4 | 3/3/4/5 | Lv4 je davao 0 mesta |
| Gilda Lv4 | samo +1 mesto | +1 mesto i jaka sposobnost za sve heroje te gilde: Warlord's Drill (+20% štete, +2 oklopa), Shadow Guild (+25% štete, +10% izbegavanja), Hawkeye (+20% štete, +1 strela), Sainthood (lečenje +40%, +2 oklopa), Grandmaster (+20% štete, aura +2 HP/s), Circle of Archmagi (+25% štete, meteor svaki 4. hitac), Order of the Banner (+20% štete, +3 oklopa), Blood Oath (+15% štete, 10% HP po ubistvu) | odluka korisnika |
| Temple Lv2 | ništa | Blessed Hands: lečenje +25% | prazna nadogradnja |
| Wizard Tower Lv3 | ništa | Fire Mastery: +15 px površine, +10% štete | prazna nadogradnja |

### Odvod zlata za heroje
| Šta | Staro | Novo |
|---|---|---|
| Oprema | 3 nivoa po slotu: 40 / 80 / 140 | 6 nivoa: 40 / 100 / 250 / 600 / 1500 / 3500; traži kovačnicu Lv 1/1/2/2/3/3 i heroja Lv 1/3/5/8/12/16; oružje +3/+6/+10/+16/+26/+40, oklop +15/+35/+60/+110/+200/+350 HP |
| Usluge i potrošna roba (`Config.SERVICES`) | samo napitak lečenja | Elixir of Strength (+25% štete 120 s, pijaca Lv2), Warding Draught (+3 oklopa 120 s, pijaca Lv3), Fine Luxuries (samo pohlepni, +5% štete 300 s), Temple Blessing (−15% primljene štete 180 s), Guild Training (XP za zlato u sopstvenoj gildi, 25 XP × nivo, na 240 s), Tavern Feast (puno lečenje i +10% štete 120 s); cena = osnovna + po nivou heroja, kupuje kad ima bar 2,5-4× cenu; porez ide kraljevstvu |

### Kontre (matrica)
| Šta | Staro | Novo |
|---|---|---|
| Wraith | bez otpora | `resist.physical` 0,35 |
| Skeleton, Wild Boar | bez oklopa | `armor` 2 |
| Holy protiv undead | bez efekta | ×1,5 (`HOLY_VS_UNDEAD`) |
| Letenje (melee prozor) | 1,5 s posle ugriza (duže od pauze 1,2 s) | `land_time` 0,4 s (wyvern), 0,6 s (zmaj) |
| Kletva Bog Hag-a | −4 oklopa | +25% primljene štete 6 s |

### Klase
| Šta | Staro | Novo |
|---|---|---|
| Knight Extra Attack (×1,4) | Lv11 | Lv5 |
| Knight Ride Down | Lv5 (+50% juriša) | Lv11 (+50% juriša, ×1,2 brzina napada) |

## Korak B: merenje posle pravila (autoplay, classic AI, 4 seed-a po mapi)
| Mapa | Pobede | Najčešće ubice |
|---|---|---|
| GV | 4/4 | - |
| HH | 2/4 | dire wolf, wild boar |
| SW, TB, GH, WV, SB, KR | 0/4 | wyvern (melee ga skoro ne povređuje), bandit archer, trol, skelet/vepar sa oklopom, wraith |

`--probe-power` (Lv20, cilj ×225-400): warrior 314, rogue 245, ranger 357, priestess 364, knight 289,
berserker 202, mage 430, **monk 2036**.

## Korak C, runda 1: kripovi i pritisak jazbina
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| Wyvern | 160 HP, 15 štete, melee 35%, prozor 0,4 s | 130 HP, 12 štete, melee 60%, prozor 0,8 s | rani melee heroji nisu imali odgovor |
| Bandit Archer | 6 štete, domet 120 | 4 štete, domet 100 | domet veći od Ranger-a, mnogo ubistava |
| Skeleton, Wild Boar `armor` | 2 | 1 | 2 je skidao 15-30% štete ranih heroja |
| Wraith `resist.physical` | 0,35 | 0,25 | |
| Kletva Bog Hag-a | +25% | +20% | |
| Grace | HH 80, SW 120, TB 110, GH 110, WV 130, SB 130 | HH 100, SW 150, TB 150, GH 140, WV 160, SB 170 | prvi pritisak dolazio pre vojske |
| `spawn_interval` jazbina | - | HH ×1,2, SW ×1,25, TB ×1,2, GH ×1,2, WV ×1,2, SB ×1,2 (Troll i Toll Cave još +10 s) | indeks pritiska iz revizije |
| Wyvern roost `spawn_interval` | TB/SB 40, KR 46 | 70 | (revizija, tačka 2) |
| Stonebridge | zlato 700, Toll Cave `max_alive` 2 | 800, 1 | (revizija, tačka 1) |
| Troll Bridge talas | trol 4. u paketu | trol 6. | prvi trol u kasnijem talasu |

Rezultat: GV 4/4, HH 2/4, SW 0/4 (2 isteka vremena: poslednja jazbina ostaje neotkrivena), TB 0/4,
GH 0/4, WV 1/4, SB 1/4, KR 0/4. Heroji u dugim partijama troše 4.000-22.000 zlata (odvod radi).

## Korak C, runda 2: manje živih čudovišta po jazbini, jake klase na Lv20
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| `max_alive` svih jazbina (mape 2-8, i jazbina bossa) | 1-4 | −1 (najmanje 1) | classic AI šalje svako čudovište na grad |
| Wraith | 11 štete | 9 | glavna ubica na GH i KR |
| Forest Spirit | 9 štete | 7 | ubija nevidljiv |
| Cave Troll | 14 štete | 12 | |
| Dire Wolf | 10 štete | 8 | uz +20% čopora najjači na HH/WV |
| Monk osnovna šteta | 9 | 11 | slab Lv1 je naduvavao odnos Lv20 |
| Monk osobine | Palm ×1,3, Ascetic +2 oklopa, Flurry ×1,5, Diamond +3 oklopa, Quivering ×1,4, Enlightened ×1,3 i +10% izbegavanja | ×1,2, +1, ×1,25, +1, ×1,15, ×1,15 bez izbegavanja | Lv20 ×2036 → ×197 |
| Mage Fireball | ×1,4 štete | ×1,25 | Lv20 ×430 → ×391 |

Rezultat runde 2 (posle popravke dve greške, vidi ispod): GV 4/4 (ranija partija), HH 4/4, SW 3/4,
TB 3/4, GH 3/4, WV 1/4, SB 1/4, KR 0/4.

### Popravljene greške otkrivene merenjem
| Šta | Problem | Popravka |
|---|---|---|
| Kupovina usluga | heroj koji kupi uslugu u krčmi, hramu ili gildi dobijao je grešku (`buy_from` je tražio `gear_tier` zgrade koja nije prodavnica) i stalno se vraćao | `buy_from` posle usluga staje ako zgrada nije prodavnica |
| Bot ne nalazi poslednju jazbinu | 6 partija je isteklo (40 min) sa jednom neotkrivenom jazbinom | bot (`main.gd`) postavlja zastavicu i na najbliže neistraženo mesto na mreži 96 px |

## Korak C, runda 3: teške mape (WV, SB, KR)
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| Wolf King (WV) nivo | 3 | 2 | ubijao Lv4-5 heroje; WV 1/4 |
| Bandit Lord (SB) nivo | 3 | 2 | 2080 HP i 39 štete na Lv3; SB 1/4 |
| Bog Mother (KR) nivo | 4 | 3 | KR 0/4, 15 palih |
| WV grace | 160 | 180 | |
| `spawn_interval` | - | WV ×1,15, SB ×1,15, KR ×1,2 | |

Rezultat runde 3: GV 4/4, HH 3/4, SW 1/4, TB 3/4, GH 2/4, WV 2/4, SB 2/4, KR 1/4. Rasipanje sa 4
seed-a je veliko (SW je bez izmena pao sa 3/4 na 1/4), zato poslednja runda meri 6 seed-ova.

## Korak C, runda 4 (završna)
| Šta | Staro | Novo | Zašto |
|---|---|---|---|
| SW grace | 150 | 170 | srednja mapa ispod cilja (~80%) |
| `spawn_interval` | - | SW ×1,15, KR ×1,15, HH ×1,1 | SW i KR ispod cilja |

## Završno stanje (runda 4, 6 seed-ova po mapi, autoplay bot, classic AI)
| Mapa | Pobede | Vreme pobeda (min) | Max nivo (prosek) | Pali heroji | Zamak HP | Zlato koje heroji potroše |
|---|---|---|---|---|---|---|
| Green Valley | 6/6 | 3,4-10,2 | 4,8 | 0,0 | 99% | 365 |
| Howling Hills | 6/6 | 6,4-11,2 | 6,0 | 0,8 | 98% | 686 |
| Spider Woods | 6/6 | 12,3-16,8 | 7,0 | 1,3 | 98% | 2068 |
| Troll Bridge | 6/6 | 9,9-16,6 | 7,7 | 3,3 | 98% | 2003 |
| Gallows Hill | 4/6 | 15,0-28,6 | 5,3 | 7,3 | 65% | 3653 |
| Wolfvale | 4/6 | 17,4-27,9 | 6,8 | 6,5 | 65% | 4050 |
| Stonebridge | 3/6 | 15,5-23,8 (porazi od 7,2 min, posle prvog talasa) | 4,7 | 8,7 | 49% | 2909 |
| King's Rest | 2/6 | 24,4-28,4 | 4,7 | 13,7 | 32% | 2755 |

Pre izmena (revizija 2): GV pobeda za 6,5 min, GH i KR pobeđeni lako (KR bez palih), SB izgubljen
pre prvog talasa (0/3). Posle koraka A: sve mape posle HH 0/4.

Kriva je sada monotona: lake i srednje mape (1-4) se dobijaju, GH i WV ~67%, SB 50%, KR 33% (finale
je najteže). Bot ne igra optimalno (ne gradi Temple/Wizard Tower na vreme), pa su teške mape za
čoveka verovatno lakše nego ovde.

`--probe-power` (Lv20, cilj ×225-400): warrior 314, rogue 245, ranger 357, priestess 364, mage 391,
monk 197, knight 289, berserker 202.

### Otvoreno (za sledeći krug)
- SW i TB su sada 100%: cilj je ~80%, može malo nazad (npr. `spawn_interval` ×0,9).
- KR 33% i SB 50%: blizu cilja (50% / 60%), ali uzorak je mali.
- Da li GH traži Mage-a/Priestess: bot ih retko gradi, pa merenje to ne pokazuje.
- Usluge i oprema: heroji troše 2.000-4.000 zlata na srednjim i teškim mapama (bilo 0-500).
