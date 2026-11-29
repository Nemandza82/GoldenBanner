# Balans i ekonomija: druga revizija (2026-11-29)

Ovo je samo izveštaj. Kod, konfiguracija i ostali dokumenti nisu menjani. Polazna tačka je
[BALANCE-AUDIT.md](BALANCE-AUDIT.md) (prva revizija). Brojke su izvedene iz `scripts/config.gd`,
`kingdom.gd`, `building.gd`, `hero.gd`, `monster.gd`, `unit.gd`, `difficulty.gd`, `main.gd` i
`scripts/maps/*.gd` u stanju na dan revizije. Drugi agent u isto vreme menja `hero.gd`,
`monster.gd` i `config.gd` (uklanja „natural“ AI, dodaje ritam odlučivanja i histerezu), pa se
pojedine brojke mogu malo pomeriti.

**Metod.** Najveći deo su formule i proračuni (Python model koji verno prati `_level_up`,
`Monster.setup`, `Config.building_stats` i `xp_for_kill`). Igra je pokrenuta samo za proveru
reda veličine: 8 headless autoplay partija (`--autoplay --speed=8 --seed=11/12`). Tri partije
(Wolfvale i dve Stonebridge) su pale dok je drugi agent imao grešku u `Hero._plan_now`, pa su
ponovljene ili označene kao nepouzdane. Autoplay je bot, a ne čovek: dobro meri pritisak i tempo,
ali ne i optimalnu igru.

**Indeks snage.** Gde piše „snaga“, to je `HP × DPS` (Lanchester), sa oklopom i izbegavanjem
merenim prema udarcu od 10. Ranger, Mage i Priestess su tu potcenjeni (domet, AoE, lečenje se ne
vide), pa su njihove brojke donja granica.

---

## 1. Rezime (najvažniji nalazi)

**1. Kriva težine kampanje je izvrnuta.** Bot je King's Rest (finale, „teško“) dobio za 18,7 min
bez ijednog palog heroja i sa zamkom Lv2. Gallows Hill (srednje) je dobio za 11,4 min sa zamkom
Lv1, samo sa Warrior-ima i Rogue-ima, iako mapa uvodi Mage-a i Knight-a. Stonebridge (teško) je
izgubljen u sve tri partije za 4,3-5 min, pre prvog talasa (330 s). Uzrok je „classic“ AI: svako
čudovište iz svake jazbine posle grace perioda ide na grad. Prava težina zato zavisi od zbira
jazbina × `max_alive` × snage čudovišta, a ne od talasa. Odnos tog pritiska prema vojsci koju
početno zlato kupi (tabela 7.2) je GV 0,11, HH 0,42, SW 0,38, TB 0,62, GH 0,38, WV 0,52,
**SB 0,70**, **KR 0,34**. Finale je lakše od Troll Bridge-a, a Stonebridge je zid.

**2. Bossovi: najslabiji je završni zmaj, a nijedan nije obavezan.** U King's Rest-u je zmaj na
Lv8 (`boss_dens`), pa ima 465 HP i 16,5 štete, a zbog ×0,75 i ×0,67 po fazama i manje. Wolf King
ima 900 HP i 22 štete, Bog Mother 1200 HP. Ostali bossovi su i dalje Lv1 i heroju Lv5 daju 1 XP.
Zmaj zato što je Lv8 daje 9000g ubici, jer se zlato bossa množi nivoom. Pobeda traži samo
uništene jazbine, a jazbina bossa ima 400-600 HP. Bossa zato ne treba ubiti, a Bandit Lord-ovo
uporište može da se sruši dok se on 90 s leči unutra.

**3. Ekonomija je i dalje snowball bez kočnice, ali je kapacitet heroja bolji.** Pijaca je i
dalje neograničena (200g za +2 g/s, isplata za 100 s), zamak je i dalje 300/600, a uslov za Lv3
se ispuni kulama (kula Lv2 košta 150g). Upkeep ne postoji. Kapacitet heroja je pao sa 8/16/40-60
na **8/14/17-44** (54 na KR), zahvaljujući tier-ovima klasa. Ipak, druga gilda osnovne klase
(400g za 4 mesta) i dalje je najjeftinije mesto u igri. Nadogradnje gilde su sada skupe
(×1/×2/×4,5), ali to herojima ne vraća zlato kroz porez.

**4. Jaki tier je skup i nije uvek jači.** Mesto za jaku klasu košta 300-380g gilde za jednog
heroja, plus 220-250g za samog heroja. Knight na Lv5 je slabiji od Warrior-a Lv5 (Extra Attack mu
stiže tek na 11), a Berserker je jači od Knight-a na svakom nivou kampanje. Mage (×968) i Monk
(×1131) su na Lv20 i dalje daleko iznad cilja ×225-400. Gilda Lv4 je sada još mrtvija nego pre:
900-2575g za +1 mesto, naspram 400-760g za drugu gildu. Temple Lv2 i Wizard Tower Lv3 i dalje ne
daju ništa osim HP-a zgrade.

**5. Matrica kontri iz backlog-a uglavnom ne postoji u brojkama.** Otpor (`resist`) sada radi,
ali ga ima samo Bone Abbot. Wraith nema fizički otpor, iako opis Mage-a kaže da ga probija.
`undead` se nigde ne čita, a holy nema bonus. „Oklopljeni“ Wild Boar i Skeleton nemaju oklop.
Letenje ne štiti od melee napada: prozor od 1,5 s posle ugriza je duži od pauze između ugriza
wyverna (1,2 s), pa melee udara punom snagom kad god se wyvern bori. Prokletstvo Bog Hag-a skida
oklop koji heroji u kampanji uglavnom nemaju.

**Šta je bolje nego u prvoj reviziji:** nivoi heroja (GH max 7, WV max 8), deljenje XP jazbine,
otpor koji se zaista primenjuje, tier kapaciteti, skuplje nadogradnje gilda, porez 15-35% na
dužim mapama (KR 27%, WV 26%) i nema više početnih heroja.

**Pet najvažnijih predloga** (detalji u odeljku 10):
1. Pritisak jazbina po mapi vezati za pravilo (indeks iz 7.2 ≤ 0,5 za teške, ≤ 0,35 za srednje)
   i Stonebridge spustiti: grace 130 → 170 s, `spawn_interval` jazbina sa trolovima +10 s,
   Toll Cave `max_alive` 2 → 1. King's Rest podići na ~0,55.
2. Bossovi: sopstvene brojke umesto nivoa (zmaj u finalu ~2400 HP / 28 štete), boss nivo 2-4 po
   mapi, zlato bossa bez množenja nivoom, XP bossa koji se deli, jazbina bossa neranjiva dok je
   boss živ.
3. Ograničenje i rastuća cena pijace i kule; druga gilda osnovne klase 3× cene; zamak 400/900.
4. Klase: Knight-ov Extra Attack sa 11 na 5, Mage i Monk epski množitelji naniže; gilda Lv4
   `cost_mult` 4,5 → 2,5 uz malu sposobnost; Temple Lv2 i Wizard Lv3 dobijaju sposobnost.
5. Kontre u podacima: Wraith `resist.physical` 0,35, Skeleton i Wild Boar `armor` 2, holy ×1,5
   protiv `undead`, prozor letenja 1,5 → 0,4 s, kletva Bog Hag-a kao +25% primljene štete.

---

## 2. Status nalaza iz prve revizije

| # | Nalaz (revizija 1) | Status | Danas |
|---|---|---|---|
| 1 | Pijaca bez ograničenja | **otvoreno** | 200g, +2 g/s, broj nije ograničen; od mape 2 (HH, zamak Lv2) |
| 2 | Nema upkeep-a, kapacitet eksplodira na Lv3 | **delimično** | tier-ovi 4/3/1 mesta; max 8/14/17-44 (bilo 8/16/40-60); druga gilda i dalje ×2 |
| 3 | Petlja zlata se gasi posle opreme T3 | **otvoreno** | oprema i dalje 520g po heroju; skupe nadogradnje gilda troše riznicu, ne zlato heroja |
| 4 | Strm XP (`XP_BELOW` 0,3) | otvoreno (brojke), **bolje u praksi** | više jazbina (5-6) × 150 XP: GH max 7, WV max 8, KR max 6 |
| 5 | Boss Lv1, ne daje XP | **otvoreno, deo gori** | Wolf King, Bandit Lord, Bone Abbot, Bog Mother su Lv1; zmaj u finalu Lv8 je najslabiji boss |
| 6 | Neograničen nivo talasa na dugim mapama | otvoreno | i dalje samo do 30 (važi za random mape) |
| 7 | Mage, Monk i Knight iznad cilja na Lv20 | **otvoreno** | ×968 / ×1131 / ×549 (osobine nisu menjane) |
| 8 | `undead`, holy i otpor ne rade | **delimično** | `resist` se primenjuje (`Monster.take_damage`), magic i holy ga zaobilaze; ima ga samo Bone Abbot; `undead` se ne čita |
| 9 | Temple i Wizard Lv2/Lv3 prazni | **delimično** | tier mesta: Temple Lv3 +1, Wizard Lv2 +1; Temple Lv2 (300g) i Wizard Lv3 (950g) prazni |
| 10 | Gilda Lv4 mrtva | **gore** | 900-2575g za +1 mesto (bilo 700) |
| 11 | Berserker > Knight | delimično | Berserker 220g, Knight 250g (bilo 160/240); Berserker i dalje jači na Lv1-9 |
| 12 | Ponos veterana preskače zastavice | **otvoreno i češće** | heroji sada dostižu Lv6-8, a prag je 75-125g, zastavica 50g |
| 13 | Redosled opreme i množitelja | **otvoreno** | `buy_from` i dalje dodaje u `damage`/`max_hp` pre množitelja |
| 14 | Zamak je jeftin tier | **otvoreno** | 300/600; uslov za Lv3 se ispuni kulama |
| 15 | Kule bez ograničenja | **otvoreno** + novo | sada i najjeftinije šire zonu gradnje (vid 300-360) |
| 16 | Prokletstvo Bog Hag-a bez efekta | otvoreno | oklop imaju samo Knight sa Plate (gilda Lv3), Mage Lv7, Monk Lv9 |
| 17 | Kratke lake mape | **otvoreno** | GV 6,5 min, 0 palih (cilj 10-20 min) |
| 18 | Besplatno lečenje u zamku | otvoreno | 4 HP/s za sve |
| - | Workeri skraćuju vremena ~2,5× | važi | `WORK_BONUS` 1 / 0,5 / 0,25 / 0,125, workera 2/3/4 |
| - | Kraljevstvo dobija fiksno 5g po ubistvu | otvoreno | i za bossa |

---

## 3. Ekonomija

### 3.1 Prihod i troškovi (stanje danas)

| Izvor / trošak | Vrednost | Napomena |
|---|---|---|
| Zamak Lv1/2/3 | 3 / 5 / 8 g/s (180 / 300 / 480 g/min) | nepromenjeno |
| Pijaca Lv1/2/3 | +2 / +3 / +4 g/s; 200, +200, +350 | neograničen broj; nova pijaca > nadogradnja |
| Krčma | heroj plaća 1,5 g/s; porez 60/75/90% | nadogradnja 175 / 350 / 800 |
| Kovačnica, napici | porez 50% | oprema 40/80/140 po slotu |
| Monk | sve nagrade (i bounty) idu u riznicu | Monk nikad ne kupuje (nema zlata) |
| Priestess | uzima 25% nagrade izlečenog heroja | **nikad ne troši** (support AI preskače kupovinu): skriveni odliv |
| Zamak → Lv2 / Lv3 | 300 (90 s) / 600 (180 s) | sa workerima ~36 / ~65 s |
| Druga gilda | ×2 cene prve | dostupna od zamka Lv3 |
| Kula | 150, +150, +300 | domet 240/270/300, vid 300/330/360 |

### 3.2 Nadogradnje gilda i cena mesta (novo: `GUILD_UPGRADE`)

Cena nadogradnje je `cena gilde × [1; 2; 4,5] × tier (1 / 1,2 / 1,5)`, zaokružena na 25g, a
vreme je 60/120/240 s. Vrednosti `upgrade_cost` i `upgrade_time` po nivoima u `BUILDINGS` za gilde
se više ne koriste (`building_stats` ih pregazi). To su mrtvi podaci koji zbunjuju.

| Gilda | Gradnja | Lv2 / Lv3 / Lv4 | Mesta Lv1-4 | Šta daje svaki nivo | Druga gilda |
|---|---|---|---|---|---|
| Warriors' Guild | 200 | 200 / 400 / 900 | 4/4/4/5 | Shield Wall / Cleave / +1 | 400g = 4 mesta |
| Tavern | 180 | 175 / 350 / 800 | 4/4/4/5 | Backstab / Vanish / +1 | 360g = 4 |
| Rangers' Guild | 250 | 300 / 600 / 1350 | 3/3/4/4 | Eagle Eye / Volley +1 / **ništa** | 500g = 3 |
| Temple | 260 | 300 / 625 / 1400 | 3/3/4/4 | **ništa** / +1 / **ništa** | 520g = 3 |
| Monastery | 200 | 250 / 475 / 1075 | 3/3/4/4 | Meditation / Iron Fist +1 / **ništa** | 400g = 3 |
| Wizard Tower | 320 | 475 / 950 / 2150 | 1/2/2/3 | +1 / **ništa** / +1 | 640g = 1 |
| Knights' Hall | 380 | 575 / 1150 / 2575 | 1/2/2/3 | Lance +1 / Plate / +1 | 760g = 1 |
| Berserker Lodge | 300 | 450 / 900 / 2025 | 1/2/2/3 | War Cry +1 / Blood Rage / +1 | 600g = 1 |

Zaključci:
- **Gilda Lv4 je mrtva.** Warrior Lv4 košta 900g za 1 mesto, a druga gilda 400g za 4. Knight
  Lv4 košta 2575g za 1 mesto, a drugi Knights' Hall 760g za 1. Lv4 se dostiže samo na King's Rest
  (`guild_lv4`), gde je i najslabija opcija.
- **Medium gilde Lv4 (1075-1400g) ne daju ništa** (mesta 4 → 4). To je i greška u tabeli
  kapaciteta: Lv4 ne dodaje mesto medium klasama.
- **Najjeftinije mesto u igri je i dalje druga gilda osnovne klase** (90-100g po mestu). Na zamku
  Lv3 druga Warriors' Guild i Tavern daju +8 mesta za 760g.

### 3.3 Kapacitet heroja po nivou zamka

| Zamak | Gilde | Mesta (gilde Lv1) | Mesta (sve nadogradnje) |
|---|---|---|---|
| Lv1 Keep | W, R | 8 | 8 |
| Lv2 Castle | + Ranger, Temple/Monastery | 14 | 14 (medium Lv3 traži zamak Lv3) |
| Lv3 Stronghold | + Mage, Knight, Berserker | 17 | 22 |
| Lv3 + druge gilde | ×2 | 34 | 44 (54 sa Lv4 na KR) |

Backlog cilja 12-20 heroja na kraju Expert mape. Autoplay je završio sa 8 (GH), 14 (KR) i 14 (WV).
Na velikim random mapama, gde se dostižu druge gilde, kapacitet je 34-44.

### 3.4 Isplativost investicija u prihod

| Investicija | Cena | +g/s | Isplata |
|---|---|---|---|
| Nova pijaca | 200 | +2 | **100 s** |
| Pijaca → Lv2 / Lv3 | 200 / 350 | +1 / +1 | 200 / 350 s |
| Zamak → Lv2 | 300 | +2 | 150 s |
| Zamak → Lv3 | 600 | +3 | 200 s |

Najkraća kampanjska mapa traje 6,5 min, pa se svaka investicija u prihod isplati 2-4 puta. Prihod
i dalje uvek pobeđuje vojsku, čim pritisak to dozvoli.

### 3.5 Vreme do ključnih tačaka (model: samo prihod zamka, 2-3 workera)

| Mapa (zlato) | Gilda + 4 W (640) | Pun Lv1 (W4 + R4, 1320) | Zamak Lv2 | Zamak Lv3 |
|---|---|---|---|---|
| GV (450) | 63 s | ~4,8 min | nije dostupno | nije dostupno |
| HH (480) | 53 s | ~4,7 min | ~3,5 min (uz 4 W) | nije dostupno |
| SW (600) | 13 s | ~4 min | ~3 min | nije dostupno |
| TB (650) | 0 s | ~3,7 min | ~2,8 min | ~6-8,5 min |
| GH (600) | 13 s | ~4 min | ~3 min | ~6,5-9 min |
| WV / SB (700) | 0 s | ~3,4 min | ~2,5 min | ~6-8 min |
| KR (800) | 0 s | ~2,9 min | ~2 min | ~5,5-7,5 min |

Najjeftiniji put do Lv3 je guild 200 + krčma 180 + 2 kule 300 + kula → Lv2 150 + zamak 900. Uslov
„4 zgrade, 1 na Lv2“ se ispuni kulama i ne traži nikakvu stvarnu odluku. Autoplay ni na jednoj
mapi nije stigao do zamka Lv3 (GH Lv1, KR i WV Lv2), pa je sadržaj zamka Lv3 (Mage, Knight,
Berserker, druge gilde) bio nepotreban za pobedu.

### 3.6 Petlja zlata i odlivi

Petlja je ista kao u prvoj reviziji, sa dve nove pojave:
- **Priestess gomila zlato.** Uzima 25% nagrade izlečenog heroja (`_share_with_healers`), ali kao
  support nikad ne ide u kupovinu ni u krčmu. To je odliv koji se ne oporezuje i smanjuje
  potrošnju heroja koji zaista kupuju.
- **Monk je izvor prihoda samo kroz odbranu.** Ubija napadače u gradu i vraća njihovo zlato i
  bounty u riznicu. To je malo (Lv3 vuk daje 16g), ali bez rizika.

Porez je na dužim mapama u cilju iz backlog-a: KR 1520 od 5685 (27%), WV 1931 od 7474 (26%). Na
kratkim mapama je mali: GV 135 od 1309 (10%), GH 355 od 2409 (15%). Gomilanje zlata je nestalo,
jer autoplay sve troši na bounty, ali to je osobina bota. Igrač i dalje nema korisnog troška u
kasnoj igri osim nadogradnji koje su loša vrednost (Lv4).

### 3.7 Dominantne strategije, mrtve opcije, snowball, gladovanje

| Tip | Stavka | Zašto |
|---|---|---|
| Dominantno | Više pijaca od mape 2 | isplata 100 s, bez ograničenja, šire zonu gradnje |
| Dominantno | Kule kao „puzanje“ zone gradnje | 150g, vid 300 → zona 264 px (ostale zgrade 211 px) |
| Dominantno | Warrior + Rogue do kraja kampanje | 50-100g po mestu; GH i KR dobijeni bez jakih klasa |
| Dominantno | Berserker umesto Knight-a | jači i jeftiniji na svim nivoima kampanje |
| Mrtvo | Gilda Lv4 (sve) | 900-2575g za 1 mesto ili ništa (medium) |
| Mrtvo | Temple Lv2, Wizard Lv3, Ranger Lv4, Monastery Lv4 | samo HP zgrade |
| Mrtvo | Pijaca Lv2/Lv3 kao prihod | nova pijaca daje duplo više za istu cenu |
| Skoro mrtvo | Zastavica 50g za heroje Lv6+ | ponos veterana 75-125g |
| Gladovanje | Hard mape sa mnogo jazbina | SB: 12 čudovišta u gradu za 160 s, a početno zlato kupi 4-5 heroja |
| Snowball | Pijace + zamak bez kočnice | sve što preživi prvih 5 min pobeđuje |

---

## 4. Heroji

### 4.1 Cena i obuka (danas)

| Klasa | Tier | Cena | Obuka | Promena od revizije 1 |
|---|---|---|---|---|
| Warrior | osnovni | 110 | 15 s | - |
| Rogue | osnovni | 125 | 12 s | - |
| Ranger | srednji | 145 | 14 s | - |
| Priestess | srednji | 150 | 16 s | obuka 20 → 16 |
| Monk | srednji | 130 | 14 s | 80 → 130 |
| Mage | jak | 230 | 24 s | 170 → 230 |
| Knight | jak | 250 | 26 s | 240 → 250 |
| Berserker | jak | 220 | 22 s | 160 → 220 |

### 4.2 Snaga po nivoima (model, bez opreme)

HP / udarac (sa expertise) / pauza, i indeks snage u odnosu na sopstveni Lv1. Cilj PLAN-a:
Lv20 ≈ 15-20 heroja Lv1, odnosno indeks oko 225-400.

| Klasa | Lv1 | Lv5 | Lv10 | Lv20 | Indeks Lv5 | Lv10 | **Lv20** |
|---|---|---|---|---|---|---|---|
| Warrior | 130/14/1,00 | 198/21/0,61 | 288/30/0,61 | 784/90/0,35 | 3,9 | 8,7 | 263 |
| Rogue | 85/18/0,80 | 113/29/0,80 | 148/45/0,80 | 288/269/0,42 | 2,2 | 4,8 | 278 |
| Ranger | 90/11/1,30 | 139/17/0,79 | 204/26/0,79 | 571/86/0,56 | 4,2 | 9,8 | 339 |
| Priestess | 80/6/1,50 | 123/12/1,50 | 180/20/1,50 | 498/50/1,50 | 3,1 | 8,1 | 121 |
| Monk | 100/9/0,70 | 155/19/0,70 | 227/28/0,70 | 756/83/0,36 | 3,9 | 12,0 | **1131** |
| Mage | 70/16/1,80 | 94/33/1,80 | 124/50/1,80 | 268/265/1,38 | 2,9 | 8,7 | **968** (bez AoE) |
| Knight | 160/16/1,10 | 237/23/1,10 | 338/39/1,10 | 1081/126/0,63 | 2,2 | 8,1 | **549** |
| Berserker | 150/20/1,00 | 261/28/0,67 | 371/38/0,67 | 1099/140/0,41 | 3,8 | 7,8 | 367 (bez besa) |

Osobine nisu menjane od prve revizije, pa su odstupanja ista. Kod Monk-a i Mage-a uzrok su
`damage_mult` osobine koje se množe (Monk 1,3 × 1,4 uz ×1,5 × 1,3 brzine; Mage 1,25 × 1,4 × 1,3),
plus oklop i izbegavanje.

### 4.3 Poređenje klasa na nivoima kampanje (Lv1-9)

Snaga u odnosu na Warrior-a Lv1 = 1,0. Prvi broj je bez gilde, drugi sa sposobnostima gilde Lv3
(Shield Wall, Backstab, Plate, War Cry i bes ~+25%, Iron Fist, prosečan juriš +10%).

| Klasa | Lv1 | Lv3 | Lv5 | Lv7 | Lv9 |
|---|---|---|---|---|---|
| Warrior | 1,0 / 1,3 | 1,3 / 1,8 | 3,9 / 5,2 | 5,7 / 7,6 | 12,1 / 16,1 |
| Rogue | 1,1 / 1,6 | 1,4 / 2,0 | 2,4 / 3,5 | 2,9 / 4,3 | 5,6 / 8,4 |
| Ranger (1 meta) | 0,4 | 0,6 | 1,8 | 2,2 | 3,7 |
| Knight | 1,4 / 2,0 | 1,8 / 2,6 | **3,2 / 4,5** | 5,5 / 9,6 | 10,7 / 18,7 |
| Berserker | 1,6 / 2,4 | 2,4 / 3,5 | **6,2 / 9,0** | 7,4 / 10,7 | 11,9 / 17,1 |
| Monk | 0,7 / 0,8 | 1,1 / 1,4 | 2,8 / 3,3 | 3,5 / 4,2 | 7,8 / 9,3 |
| Mage (1 meta, AoE ×~3) | 0,3 | 0,5 | 1,0 | 1,7 | 2,8 |
| Priestess | 0,2 | 0,3 | 0,5 | 0,7 | 1,3 |

- **Knight Lv5 je slabiji od Warrior-a Lv5** (3,2 naspram 3,9 bez gilde), jer Warrior dobija
  Extra Attack ×1,65 na 5, a Knight tek na 11 (×1,4). Knight-u pomažu tek Plate (+3 oklopa, gilda
  Lv3, ukupno 1725g ulaganja) i Bulwark na Lv7.
- **Berserker je najjači melee na svakom nivou kampanje** i jeftiniji je od Knight-a.
- **Oklop je u kampanji ogroman.** Udarci čudovišta su 4-15, pa +3 oklopa skida 20-60% štete
  (vuk Lv1: 5 → 2). Zato Plate i Bulwark više vrede nego što izgleda, a Mage-ov Mana Shield na
  Lv7 je za krhkog heroja vredniji od bilo kog `damage_mult`.

### 4.4 Isplativost: snaga po zlatu i po mestu

„Cena po heroju“ = cena heroja + gilda podeljena na mesta Lv1.

| Klasa | Cena po heroju | Snaga Lv1 | Snaga / 100g | Napomena |
|---|---|---|---|---|
| Warrior | 110 + 50 = 160 | 1820 | **1,14** | referenca |
| Rogue | 125 + 45 = 170 | 1912 | 1,12 | beži od 2+ čudovišta |
| Monk | 130 + 67 = 197 | 1286 | 0,65 | samo brani grad, ne ide na jazbine |
| Ranger | 145 + 83 = 228 | 762 | 0,33 | domet, kiting i Volley nisu uračunati |
| Priestess | 150 + 87 = 237 | 320 | 0,14 | vrednost je lečenje 7,5 HP/s |
| Berserker | 220 + 300 = 520 | 3000 | 0,58 | bes do +100% |
| Knight | 250 + 380 = 630 | 2327 | 0,37 | juriš ×2, Rally +10% |
| Mage | 230 + 320 = 550 | 622 | 0,11 (oko 0,34 sa AoE) | AoE puna šteta u 40 px |

Jake klase su 2-3× skuplje po jedinici snage. To je u skladu sa odlukom „malo, ali dragoceno“,
pod uslovom da je pojedinačni heroj zaista jači. Za Knight-a to na Lv3-6 nije tačno.

### 4.5 Monk naspram Priestess (Monastery xor Temple)

| | Monastery / Monk | Temple / Priestess |
|---|---|---|
| Gradnja / heroj | 200 / 130 | 260 / 150 |
| Uloga | čuva grad (build zona + napadnute zgrade), nikad ne lovi nagrade | prati ranjene heroje, leči 7,5 HP/s, mass heal na Lv5 |
| Učešće na jazbinama | **nema** (nema XP jazbine osim ako je slučajno u 450 px) | da (deli XP ubistva 50%) |
| Nadogradnje | Lv2 aura, Lv3 +20% štete i +1 mesto | Lv2 **ništa**, Lv3 +1 mesto |
| Ekonomija | nagrade u riznicu | uzima 25% nagrada, ne troši |
| Snaga Lv20 | ×1131 (najjači heroj u igri) | ×121 |

Izbor je sada stvarniji nego u prvoj reviziji, jer Monk ne čisti mapu. Ostaju dva problema: Monk
na Lv20 je najjači heroj u igri iako ne izlazi iz grada, a Temple Lv2 je prazan.

### 4.6 Oprema i napici

Nepromenjeno: fiksni bonusi (+3/+6/+10 štete, +15/+35/+60 HP) najviše vrede slabim herojima niskog
nivoa, a na epskim nivoima malo znače. Greška u redosledu (`buy_from` dodaje bonus pre `_level_up`
množitelja) je i dalje tu. Novo: Monk i Priestess nikad ne kupuju, pa kovačnica i pijaca za njih
ne postoje. Knight i Berserker imaju veliku osnovnu štetu, pa im +10 vredi relativno najmanje.

---

## 5. Čudovišta

### 5.1 Kripovi na Lv1 (kampanja je Lv1-4, talasi kasnije Lv5-9)

Snaga u odnosu na Warrior-a Lv1 (1820).

| Vrsta | HP / šteta / DPS | Snaga | Zlato | Posebno | Uloga po backlog-u | Da li brojke podržavaju ulogu |
|---|---|---|---|---|---|---|
| Wolf | 28 / 5 / 5,6 | 0,09 | 8 | brz | roj | da |
| Bandit | 50 / 6 / 5,5 | 0,15 | 14 | krade 8g | lopov | da |
| Bandit Archer (novo) | 40 / 6 / 4,3 | 0,09 | 14 | domet 120, lovi heroje | strelac | da, ali je slab; domet 120 > Ranger 90 |
| Cave Troll | 160 / 14 / 9,3 | **0,82** | 30 | regen 3 HP/s | razbijač | da; u classic AI ne bira zgrade posebno |
| Skeleton | 55 / 8 / 6,7 | 0,20 | 14 | `undead` (ne radi ništa) | oklopljeno jezgro | **ne**, nema oklop |
| Wraith | 70 / 11 / 6,9 | 0,26 | 22 | domet 90, ignoriše oklop | otporan na fiz. | **ne**, nema `resist` |
| Ghoul | 45 / 7 / 8,8 | 0,22 | 12 | lifesteal 30% | roj | da |
| Dire Wolf | 90 / 10 / 10 | 0,49 | 25 | vukovi u 120 px +20% | podrška | da |
| Wild Boar | 110 / 12 / 8,6 | 0,52 | 22 | juriš ×2 | oklopljeno jezgro | delom (HP, ne oklop) |
| Forest Spirit (novo) | 70 / 9 / 5,6 | 0,22 | 20 | stealth 90 px, ignoriše oklop, domet 100 | strelac | da, ali stealth 90 poništava domet Ranger-a i kula vide samo kad je heroj blizu |
| Wyvern (novo) | 160 / 15 / 12,5 | **1,10** | 35 | leti, melee 35% između ugriza | letač | **slabo**: melee pun dok se bori (vidi 5.3) |
| Drowner (novo) | 80 / 9 / 7,5 | 0,33 | 18 | vuče 40 px, usporava 0,6 na 2 s | kontrola | da |
| Bog Hag (novo) | 65 / 8 / 5,0 | 0,18 | 22 | kletva −4 oklopa, leči 10 HP / 3 s | podrška | delom: kletva skoro bez efekta |
| Giant Leech (novo) | 50 / 4 / 5 + DoT 3 | 0,22 | 10 | DoT ignoriše oklop i izbegavanje | roj | da, DoT 15 po ugrizu je jači od samog ugriza |
| Giant Toad (novo) | 90 / 7 / 5,0 | 0,25 | 18 | domet 80, vuče 50, DoT 2 | kontrola | da |

- Cave Troll i Wyvern su znatno iznad ostalih (0,8-1,1 Warrior-a Lv1). To su jedina dva kripa
  koja sama mogu da ubiju heroja Lv1. U Stonebridge partijama su ubili 6 od 6 heroja (trolovi 4,
  wyvern 2).
- Zlato prati snagu linearno. Wyvern i trol vrede 3-4 vuka u zlatu, a 7-12 vukova u snazi.

### 5.2 Bossovi

| Boss | Nivo | HP | Šteta / pauza | Faze | Zlato ubici | XP (heroj Lv5) | Mapa |
|---|---|---|---|---|---|---|---|
| Bone Abbot (mini) | 1 | 1100 (vs fiz. 1833) | 18 / 1,5 s, domet 90, ignoriše oklop | 3× dozivanje (S, S+G, S+W), cap 6, 15 s | 400 | 1 | GH |
| Wolf King | 1 | 900 | 22 / 1,3 s | 2× 3 vuka Lv1, cap 6 | 300 | 1 | WV |
| Bandit Lord | 1 | 1300 (efektivno ~1950) | 26 / 1,4 s, krade 20g | beži na 50%, 90 s leči 1%/s, vraća se sa 3 bandita + 2 trola | 400 | 1 | SB |
| Bog Mother | 1 | 1200 (bilo 1600) | 14 / 1,7 s + DoT 2 | 4× dozivanje, cap 4, 20 s | 500 | 1 | KR |
| Three-Headed Dragon | **8** (KR) | **465** | 16,5 / 1,8 s, plamen u konusu 120 px | ×0,75 i ×0,67 štete | **9000** | 140 | KR |
| Three-Headed Dragon | 28 / 30 (random) | 14.775 / 21.277 | 329 / 451 u konusu | | 29.000 / 31.000 | | random |

Problemi:
- **Finale je antiklimaks.** Zmaj Lv8 ima polovinu HP-a Wolf King-a, a plamen od 16,5 je slabiji
  od udarca Bandit Lord-a. Autoplay je KR završio bez palih heroja.
- **Zlato bossa raste sa nivoom** (`gold_reward × (1 + 0,5 × (L − 1))`). Zmaj Lv8 daje 9000g
  jednom heroju, a Lv28 29.000g. Zlato bossa treba da bude fiksno.
- **Boss nije potreban za pobedu.** Pobeda je „sve jazbine uništene“. Jazbina bossa ima HP
  zamenjene jazbine (400, ili 600 sa `lair_level` 2), a Warrior-ov Cleave pogađa i jazbine. Na
  KR su obe jazbine bossova `max_alive` 1 i `spawn_interval` 32 s, dakle najslabije jazbine na
  mapi.
- **Bandit Lord-ov povratak se retko vidi.** Kad pobegne, heroji ostaju kod uporišta (600 HP) i
  sruše ga za manje od 90 s. Partija se završi pre nego što se on vrati.
- **Dozvana pomoć je Lv1** (nivo bossa), pa su faze vizuelni događaj bez pritiska.
- **XP bossa** je 10 × nivo bossa, i to samo za ubicu.

### 5.3 Letenje u praksi

`take_damage` smanjuje melee štetu na `flying_melee_taken` samo ako je od poslednjeg ugriza prošlo
više od 1,5 s. Wyvern ugrize na svakih 1,2 s (zmaj na 1,8 s), a `_bit_at` se osvežava na svaki
udarac, i na zgradu. Dok se wyvern bori, melee heroji udaraju punom snagom. Umanjenje važi samo dok
leti između meta. Matrica kontri („Berserker −− protiv letača“, „Ranger ++“) se zato ne vidi u
igri. Wyvern je u praksi brži trol bez regeneracije.

---

## 6. XP i nivoi u kampanji

### 6.1 Izvori XP-a

| Izvor | XP | Ko dobija |
|---|---|---|
| Ubistvo čudovišta Lv M | 10 × M × (1 + 0,25 po nivou iznad / −0,3 po nivou ispod), u granicama 0,1-2,0 | samo ubica (Priestess 50%) |
| Uništena jazbina | 150 (fiksno, bez obzira na nivo jazbine i bossa) | svi heroji u 450 px |
| Zastavica | 10 | heroj koji stigne |
| Boss | kao ubistvo (10 × nivo) | samo ubica |

Prag nivoa: Lv5 = 400, **Lv7 = 840**, **Lv9 = 1440** ukupnog XP-a.

### 6.2 Procena po mapi (heroj prisutan kod svih jazbina)

| Mapa | Jazbina | XP od jazbina | Nivo čudovišta (den / talasi) | Procena max | Autoplay (max / prosek) |
|---|---|---|---|---|---|
| GV | 2 | 300 | 1-2 / 1-3 | 4-5 | 5 / 3,6 |
| HH | 3 | 450 | 1-3 / 1-5 | 5 | - |
| SW | 5 | 750 | 1-3 / 1-5 | 6 | - |
| TB | 5 | 750 | 1-4 / 1-6 | 6-7 | - |
| GH | 5 | 750 | 1-3 / 1-6 | 6-7 | **7** / 5,3 |
| WV | 6 | 900 | 1-5 / 1-9 | 7-8 | 8 / 4,7 (nepouzdano) |
| SB | 6 | 900 | 1-5 / 1-9 | 7-8 | poraz za 5 min |
| KR | 6 | 900 | 1-2 (`max_level` 1) / 1-6 | 6-7 | 6 / 4,4 |

- **Lv7 se sada dostiže na srednjim mapama, a Lv9 se ne dostiže nigde.** Osobine sa Lv9
  (Unbreakable, Deadeye, Elusive, Martyr, Meteor, Vanguard, Undying, Ascetic) i expertise +30% u
  kampanji ne postoje.
- Na dugim mapama su talasi glavni izvor XP-a za veterane. Nivo talasa raste sa vremenom
  (`level_growth` 0,4-0,7 po talasu), a jazbine samo do `den_growth_cap` 1-2. To je dobro, ali
  nagrađuje odugovlačenje.
- **King's Rest ima najniže nivoe čudovišta u kampanji** (sve jazbine Lv1, rast do +1). Heroji tu
  napreduju sporije nego na GH.
- Nema prenosa heroja između mapa, pa se svaka mapa igra od Lv1. Cilj „heroji su vredni“ u
  kampanji važi samo u okviru jedne mape.

---

## 7. Mape: kriva težine

### 7.1 Parametri mapa (danas)

| # | Mapa | Težina | Zlato | Grace | Jazbine (max_alive ukupno) | Rast (interval / cap) | Talasi (prvi / interval, veličina → cap, nivo/talas) | Boss |
|---|---|---|---|---|---|---|---|---|
| 1 | Green Valley | lako | 450 | 90 | 2 (6), 700 HP | 180 / 1 | 300 / 195, 3 → 7, +0,4 | - |
| 2 | Howling Hills | lako | 480 | 80 | 3 (9) | 160 / 1 | 210 / 140, 4 → 10, +0,7 | - |
| 3 | Spider Woods | srednje | 600 | 120 | 5 (10) | 200 / 1 | 330 / 170, 3 → 8, +0,5 | - |
| 4 | Troll Bridge | srednje | 650 | 110 | 5 (10) | 200 / 1 | 300 / 165, 3 → 9, +0,5 | - |
| 5 | Gallows Hill | srednje | 600 | 110 | 5 (11) | 190 / 1 | 280 / 160, 4 → 10, +0,6 | Bone Abbot Lv1 |
| 6 | Wolfvale | teško | 700 | 130 | 6 (13) | 200 / 2 | 330 / 160, 3 → 11, +0,6 | Wolf King Lv1 |
| 7 | Stonebridge | teško | 700 | 130 | 6 (12) | 200 / 2 | 330 / 160, 3 → 11, +0,6 | Bandit Lord Lv1 |
| 8 | King's Rest | teško | 800 | 180 | 6 (10) | 240 / 1 | 400 / 170, 2 → 8, +0,4 | Bog Mother Lv1, zmaj Lv8 |

Raspored sadržaja odgovara odobrenoj tabeli iz PLAN-a (svi heroji, kripovi i bossovi se pojavljuju
na planiranim mapama).

### 7.2 Indeks pritiska

„Pritisak“ = zbir `max_alive × prosečna snaga spawn-a` po jazbinama (bez bossa i talasa), u
jedinicama Warrior-a Lv1. „Vojska“ = heroji koje početno zlato plus prihod tokom grace perioda kupi
posle gilde (≈ (zlato − 200 + 3 × grace) / 115). U classic AI sva ta čudovišta idu na grad čim se
rode.

| Mapa | Pritisak | Vojska (heroja) | **Odnos** | Ciljni odnos | Autoplay |
|---|---|---|---|---|---|
| GV | 0,5 | 4,5 | **0,11** | ≤ 0,2 | pobeda 6,5 min, 0 palih |
| HH | 1,9 | 4,5 | 0,42 | ~0,25 | (nije pokrenuto) |
| SW | 2,5 | 6,6 | 0,38 | ~0,3 | (nije pokrenuto) |
| TB | 4,2 | 6,8 | **0,62** | ~0,35 | (nije pokrenuto) |
| GH | 2,4 | 6,3 | 0,38 | ~0,4 | pobeda 11,4 min, 1 pao, zamak Lv1 |
| WV | 4,0 | 7,7 | 0,52 | ~0,45 | pobeda 23,9 min, 11 palih (partija sa greškom u AI-ju) |
| SB | 5,4 | 7,7 | **0,70** | ~0,5 | **poraz** za 4,3 / 4,6 / 5,0 min (3 partije) |
| KR | 3,4 | 9,9 | **0,34** | ~0,55 | pobeda 18,7 min, **0 palih**, zamak Lv2 |

Ciljni odnos je predlog: monotono raste po redosledu mapa. Indeks je grub (ne vidi domet, regen,
lečenje Bog Hag-a ni raspored jazbina), ali se slaže sa svim autoplay ishodima.

Zaključci:
- **Troll Bridge (mapa 4) je teži od Wolfvale-a (mapa 6).** Na TB dve jazbine šalju trolove,
  wyvern dolazi od početka, a talas #2 (veličina 4) već nosi trola.
- **Stonebridge je jedina mapa gde je autoplay gubio**, i to sva tri puta pre prvog talasa.
  Četiri pećine sa trolovima i strelcima plus wyvern daju ~12 čudovišta u gradu do 160 s, a vojska
  je tada 4-5 heroja. Ovo nije „teško, ali pobedivo“, nego je odluka pala pre nego što je igrač
  išta mogao da izabere. Za čoveka sa kulom ili dve verovatno jeste pobedivo, ali je prozor uzak.
- **King's Rest je lakši od Gallows Hill-a po odnosu** i ima najduži grace (180 s), najviše
  zlata (800), najređe spawn-ove (32-46 s) i čudovišta Lv1. Kao finale je premekan.
- **Lake mape su prekratke.** GV traje 6,5 min (cilj 10-20). HH nije meren u ovoj reviziji, ali
  po indeksu je bliže srednjoj mapi nego GV-u.
- Difficulty tabela (`difficulty.gd`) važi samo za random mape. Kampanja nema izbor težine.

### 7.3 Ciljevi iz PLAN-a (autoplay pobede ~95% / 80% / 70% / 50-60%)

Uzorak je mali (1-3 partije po mapi), ali smer je jasan: GV, GH i KR su iznad cilja (lako),
SB je daleko ispod (0 od 3). Pre bilo kakvog finog podešavanja treba 4-8 seed-ova po mapi na
stabilnom AI-ju (drugi agent ga upravo menja).

---

## 8. Zgrade: cena i korist

| Zgrada | Lv1 | Lv2 | Lv3 | Lv4 | Ocena |
|---|---|---|---|---|---|
| Zamak | 3 g/s | 300: 5 g/s, +1 worker | 600: 8 g/s, druge gilde | | jeftin, uslov za Lv3 se ispuni kulama |
| Warriors' Guild | 200: 4 | 200: Shield Wall | 400: Cleave (pogađa i jazbine) | 900: +1 | Lv2 odlična, Lv4 mrtva |
| Tavern | 180: 4, odmor 6 HP/s, 60% | 175: Backstab, 9 HP/s, 75% | 350: Vanish, 12 HP/s, 90% | 800: +1 | najbolja nadogradnja u igri (borba + porez) |
| Rangers' Guild | 250: 3 | 300: Eagle Eye | 600: Volley, +1 | 1350: ništa | Lv3 obavezna |
| Temple | 260: 3 | **300: ništa** | 625: +1 | **1400: ništa** | Lv2 i Lv4 mrtve |
| Monastery | 200: 3 | 250: aura +1 | 475: +20%, +1 | **1075: ništa** | dobra do Lv3 |
| Wizard Tower | 320: 1 | 475: +1 | **950: ništa** | 2150: +1 | Lv3 mrtva |
| Knights' Hall | 380: 1 | 575: Lance, +1 | 1150: Plate +3 oklopa | 2575: +1 | Plate je jaka u kampanji |
| Berserker Lodge | 300: 1 | 450: War Cry, +1 | 900: Blood Rage | 2025: +1 | dobra |
| Blacksmith | 250: T1 | 250: T2 | 450: T3 | | herojima bitna, Monk/Priestess je ne koriste |
| Marketplace | 200: +2 g/s | 200: +1 | 350: +1 | | Lv1 dominantan, više kopija > nadogradnja |
| Guard Tower | 150: 5,3 DPS, domet 240 | 150: 10 DPS, 270 | 300: 18 DPS, 300 | | bez ograničenja; najjeftinije širi zonu |

Napomene o kulama:
- Kula ima 0,035 DPS po zlatu, a Warrior oko 0,09 (14 DPS za 160g). Kula nije dominantna u
  borbi, ali je trajna, ne treba joj XP, ne beži i ne umire lako (300-650 HP).
- **Vid kule (300-360) širi zonu gradnje** (× 0,88 = 264-317 px). Ostale zgrade daju 211 px.
  Lanac kula je najjeftiniji način da se zona proširi ka jazbinama.
- **Domet kule Lv3 (300) je veći od `BUILD_DEN_CLEARANCE` (260).** Kula na samoj granici pokriva
  vrata jazbine (radijus 58) i ubija spawn-ove na izlasku. Kraljevstvo dobija 5g po ubistvu i
  povraćaj nedodeljenih nagrada. Ovo nisam proverio u igri, ali brojke to dozvoljavaju.

---

## 9. Matrica kontri (backlog) naspram stvarnih brojki

| Ćelija matrice | Šta kod stvarno radi | Da li važi |
|---|---|---|
| Mage ++ / Priestess ++ protiv „otporan fiz.“ | magic i holy zaobilaze `resist`; ima ga samo Bone Abbot (40%) | samo protiv jednog bossa |
| Wraith = otporan na fiz. | nema `resist`, samo ignoriše oklop heroja | **ne** |
| Holy (Priestess, Monk) protiv undead | `undead` se ne čita, holy nema bonus | **ne** |
| Rogue + / Mage ++ protiv oklopljenog jezgra | Boar i Skeleton nemaju `armor` (polje postoji: `Monster.setup` čita `def.armor`) | **ne** (ćelija je prazna) |
| Ranger ++ / Tower ++ / Berserker −− protiv letača | melee je pun dok se wyvern bori (5.3) | **slabo** |
| Ranger ++ protiv razbijača | trol 40 px/s, Ranger 70 px/s, kiting 45 px | da |
| Monk ++ protiv lopova | Monk nema zlata, bandit nema šta da ukrade | da |
| Monk − protiv bossa | Monk nikad ne ide do jazbine | da (0, ne −) |
| Knight ++ protiv strelca | brzina 85 i juriš ×2 | da |
| Ranger protiv Forest Spirit-a (strelac) | stealth 90 px, a domet Ranger-a 90-140: Ranger ne može da puca pre nego što priđe | protiv (kontra je melee) |
| Kontrola (Drowner, Toad) | pull i slow rade | da |
| Bog Hag kao podrška | lečenje radi, kletva skida oklop koji heroji nemaju | pola |

Za GH to znači da Mage i Knight nisu potrebni: jedini kontra-slučaj je Bone Abbot, a i on pada od
fizičke štete (bot ga je oborio Warrior-ima i Rogue-ima).

---

## 10. Predlozi (rangirano po uticaju)

Oznake: **[podaci]** = brza izmena brojki u `config.gd` ili `maps/*.gd`; **[kod]** = mala izmena
logike.

| # | Problem | Trenutno | Predlog | Zašto | Očekivani efekat |
|---|---|---|---|---|---|
| 1 | Stonebridge je zid pre prvog talasa | indeks 0,70, grace 130, pećine 18-30 s | **[podaci]** grace 130 → 170; Troll Cave i Toll Cave `spawn_interval` +10 s; Toll Cave `max_alive` 2 → 1; zlato 700 → 800 | „teško, ali pobedivo“; odluka ne sme pasti u prvih 5 min | indeks ~0,5; autoplay 40-60% pobeda |
| 2 | Izvrnuta kriva (TB > WV, KR < GH) | indeksi 0,62 / 0,52 / 0,34 | **[podaci]** TB: wyvern roost `spawn_interval` 40 → 70, trol u `pack` pomeriti sa indeksa 3 na 6 (prvi trol u talasu #5 umesto #2); KR: `spawn_interval` 32-46 → 24-30, `max_level` 1 → 2 na 3 jazbine, grace 180 → 140 | monoton rast po redosledu mapa | TB ~0,4; KR ~0,55 kao finale |
| 3 | Zmaj u finalu najslabiji boss | Lv8: 465 HP, 16,5 štete, 9000g | **[kod]** override brojki bossa u `boss_dens` (`max_hp`, `damage`, `gold_reward`), za KR ~2400 HP, 28 štete u konusu, 800g; brza **[podaci]** verzija: `boss_level` 8 → 13 (959 HP, 31 štete) | finale mora biti vrhunac | zmaj je najjači boss kampanje, bez 9000g bonusa |
| 4 | Bossovi Lv1, zlato raste nivoom | 4 bossa Lv1; zlato × (1 + 0,5 × (L − 1)) | **[podaci]** `boss_level` po mapi: Bone Abbot 2, Wolf King 3, Bandit Lord 2 (posle tačke 1), Bog Mother 4; **[kod]** zlato bossa bez nivoa | boss jači od svoje jazbine | bossovi 1400-2300 HP; dozvani kripovi prate nivo |
| 5 | Boss nije obavezan | pobeda = sve jazbine | **[kod]** jazbina bossa ne prima štetu dok je boss živ (ili dok je u jazbini pobegli Bandit Lord) | cilj mape je „ubij bossa“ | Bandit Lord-ov povratak se vidi; boss je stvarni cilj |
| 6 | XP bossa i jazbina | boss 10 × nivo, samo ubici; jazbina fiksno 150 | **[kod]** XP bossa 150 × nivo bossa, deli se u 450 px; `XP_DEN` × `lair_level`; **[podaci]** `XP_BELOW` 0,3 → 0,2 | Lv9 osobine treba videti na teškim mapama | max Lv8-9 na WV/SB/KR, Lv6-7 na srednjim |
| 7 | Pijaca bez ograničenja | 200g, +2 g/s | **[kod]** +50% cene za svaku sledeću (200/300/450), najviše 1/2/3 po nivou zamka | Majesty: kopije poskupljuju | nadogradnja pijace dobija smisao; slabiji snowball |
| 8 | Kule: bez ograničenja, šire zonu, domet > zaštitna zona | 150g; vid 300-360; domet 300 > 260 | **[kod]** +40g po sledećoj kuli (backlog); **[podaci]** `BUILD_DEN_CLEARANCE` 260 → 320 ili domet Lv3 300 → 280; **[kod]** za zonu gradnje kula koristi `BUILDING_SIGHT` | kula je dopuna, ne alat za puzanje | nema farmanja spawn-ova i lanca kula do jazbine |
| 9 | Druga gilda osnovne klase prejeftina | ×2, 4 mesta | **[podaci]** `SECOND_GUILD_COST_MULT` 2 → 3; **[kod]** druga gilda ima −1 mesto (3/2/1 po tier-u) | „heroji vredni i malobrojni“ | max na zamku Lv3 ~37 umesto 44 |
| 10 | Zamak kao tier nije odluka | 300/600; Lv3 uslov ispune kule | **[podaci]** 400 / 900, `requires_buildings` [3, 0] / [5, 1]; **[kod]** Lv2 zgrada mora biti gilda | AoE/SC: tier košta i traje | Lv3 oko 9-11 min, stvarna dilema „vojska ili tier“ |
| 11 | Knight slabiji od Warrior-a na Lv5, Berserker > Knight | Knight Extra Attack na 11; cena 250 vs 220 | **[podaci]** Knight: `knight_extra_attack` (×1,4) na 5, Ride Down na 11; Berserker cena 220 → 240 | jak tier mora biti jak po heroju | Knight Lv5 ≈ 4,5 (bez gilde, Warrior 3,9), Berserker i Knight u istom pojasu |
| 12 | Mage i Monk iznad cilja na Lv20 | ×968 / ×1131 | **[podaci]** Mage: Fireball ×1,4 → ×1,2, Inferno ×1,3 → ×1,15; Monk: Quivering Palm ×1,4 → ×1,2, Flurry ×1,5 → ×1,3 | cilj ×225-400 | prvi korak: Mage ~×730, Monk ~×840; ostatak odstupanja je oklop i izbegavanje (npr. Monk Enlightened dodge 0,1 → 0, Mage Arcane Armor +4 → +2), proveriti sa `--probe-power` |
| 13 | Gilda Lv4 mrtva, medium Lv4 prazan | `cost_mult` 4,5; medium 4 → 4 | **[podaci]** `cost_mult` [1, 2, 4,5] → [1, 2, 2,5]; medium kapacitet [3, 3, 4, 4] → [3, 3, 4, 5]; uz malu sposobnost (npr. +10% štete heroja te gilde) | Lv4 kao izbor kvaliteta | Lv4 se kupuje na KR i random mapama |
| 14 | Temple Lv2, Wizard Lv3 prazni | samo HP | **[podaci]** Temple Lv2: `heal_mult` 1,2 kroz sposobnost; Wizard Lv3: `aoe_bonus` +15; **[kod]** `hit()` i `_heal()` čitaju i sposobnosti gilde (`bonus_sum` umesto `feat_sum`/`feat_prod`) | svaka nadogradnja nešto daje | izbor nadogradnje postaje stvaran |
| 15 | Kontre ne postoje u brojkama | samo Bone Abbot ima `resist` | **[podaci]** Wraith `resist: {physical: 0,35}`, Skeleton `armor` 2, Wild Boar `armor` 2; **[kod]** holy ×1,5 protiv `undead` (2 reda u `Monster.take_damage`) | matrica iz backlog-a | Mage, Priestess i Monk dobijaju jasnu ulogu na GH |
| 16 | Letenje ne štiti | prozor 1,5 s > ugriz 1,2 s | **[podaci]** novo polje `land_time` 0,4 s (umesto konstante 1,5) | „strele, magija i kule ga obaraju“ | Ranger i kula stvarno kontriraju wyvernu |
| 17 | Kletva Bog Hag-a | −4 oklopa | **[kod]** kletva = +25% primljene štete 6 s | efekat na svim nivoima | močvara je opasna i za Lv3-6 |
| 18 | Ponos veterana | 25g × (L − 3), važi i za zastavice | **[kod]** prag ne važi za zastavice i jazbine; **[podaci]** ili `VETERAN_BOUNTY_PER_LEVEL` 25 → 15 | igrač ne zna zašto zastavica stoji | istraživanje radi i sa Lv6-8 |
| 19 | Priestess gomila zlato | 25% nagrade, ne troši | **[podaci]** `share` 0,25 → 0,1; ili **[kod]** njen deo ide u riznicu (kao `loot_mode: return`) | odliv bez poreza | više poreza, doslednija uloga |
| 20 | Redosled opreme | bonus ulazi u množitelje | **[kod]** osnova × mult + oprema | predvidiva vrednost opreme | |
| 21 | Lake mape prekratke | GV 6,5 min | **[podaci]** GV jazbine 700 → 1000 HP, treća jazbina (vukovi, 2 alive) | učenje sistema | ~9-12 min |
| 22 | Mrtvi podaci | `upgrade_cost`/`upgrade_time` gilda u `BUILDINGS` | **[podaci]** obrisati ili označiti „ignorisano, vidi GUILD_UPGRADE“ | sledeći balanser menja pogrešan broj | |
| 23 | Kampanja bez izbora težine | `Difficulty` samo za random | **[kod]** primeniti istu tabelu i na kampanju (Easy/Normal/Hard) | jedna mapa za više tipova igrača | po odluci korisnika |

### Predlog redosleda balansa

1. **Sačekati da drugi agent završi AI** (cadence i histereza menjaju pritisak). Zatim ponoviti
   baznu liniju: 4 seed-a po mapi, `--result-file`, ista komanda.
2. **Kriva mapa** (tačke 1, 2, 21): podesiti jazbine, grace i zlato po indeksu iz 7.2 dok autoplay
   ne da ~95 / 80 / 70 / 50-60%.
3. **Bossovi i XP** (3, 4, 5, 6): bossovi kao vrhunac mape, Lv9 vidljiv na teškim mapama.
4. **Ekonomija** (7, 8, 9, 10): kočnice snowball-a. Posle toga ponovo proveriti krivu, jer
   sporija ekonomija otežava sve mape.
5. **Klase i kontre** (11, 12, 15, 16, 17): Knight/Berserker, epski množitelji, matrica u
   podacima. Proveriti sa `--probe-power`.
6. **Mrtve nadogradnje i sitnice** (13, 14, 18, 19, 20, 22, 23).

---

## 11. Poređenje sa klasicima (kratko)

| Princip | Klasik | Mi danas | Pouka |
|---|---|---|---|
| Rastuća cena kopija | Majesty: svaka sledeća zgrada iste vrste je skuplja | pijaca i kula fiksne cene | tačke 7 i 8 |
| Kočnica za veliku vojsku | Warcraft III: upkeep (prihod pada iznad 50 i 80 hrane) | samo mesta u gildama; druga gilda ×2 | tačka 9; meki upkeep ostaje opcija |
| Tier kao odluka | AoE II: doba košta nekoliko minuta prihoda i traje 2-3 min; StarCraft: Lair/Hive | zamak < 2 min prihoda, uslov ispune kule | tačka 10 |
| XP od kripova | WC III: XP se deli među herojima u blizini i pada sa nivoom heroja | samo ubica, strmo opada; jazbina deli | tačka 6 |
| Boss kao cilj | WC III kampanje i Majesty misije: misija se završava padom vođe | boss opcion | tačka 5 |
| Kontre preko tipova štete | WC III: napad i oklop po tipu (piercing slab protiv fortified i sl.) | tipovi postoje, ali skoro niko nema otpor | tačka 15 |
| Prvi pritisak | StarCraft/WC III: prvi napadi stižu kad protivnik ima sličnu vojsku | SB: 12 čudovišta na 4-5 heroja pre prvog talasa | tačka 1 |

Šta ne preuzimati: složenu ekonomiju radnika (SC/AoE) i tvrdi prag 0% XP-a od kripova (WC III), jer
nemamo PvP i heroji rastu samo od kripova i jazbina.

## 12. Izvori

- Majesty (porez, kupovina heroja, zgrade): https://www.wikipedia.org/wiki/Majesty:_The_Northern_Expansion,
  https://gamicus.fandom.com/wiki/Majesty:_The_Fantasy_Kingdom_Sim
- Majesty Gold HD, vodič kroz zgrade (rastuća cena kopija): https://gameplay.tips/guides/6588-majesty-gold-hd.html
- Majesty walkthrough (pijace, krčma): https://the-spoiler.com/STRATEGY/Cyberlore/majecty.1.html
- Warcraft III upkeep: https://classic.battle.net/war3/basics/upkeep.shtml
- Warcraft III heroji, XP i kripovi: https://classic.battle.net/war3/basics/heroes.shtml
- Warcraft III tipovi napada i oklopa: https://classic.battle.net/war3/basics/armorandweapontypes.shtml
- StarCraft supply: https://liquipedia.net/starcraft/Supply
- Age of Empires II napredovanje kroz doba: https://www.ageofempires.com/learn-to-play/advancing-aoe2/,
  https://liquipedia.net/ageofempires/Castle_Age

Brojke klasika su navedene samo kao principi. Ništa nije prepisano.

## Prilog: autoplay partije ove revizije

`godot_console --headless --path . -- --autoplay --map=<id> --seed=<n> --speed=8 --time-limit=2400`

| Mapa | Seed | Ishod | Vreme | Nivo (max / prosek) | Heroji (živi / regrutovani / pali) | Zamak | Prihod / porez | Napomena |
|---|---|---|---|---|---|---|---|---|
| Green Valley | 11 | pobeda | 6,5 min | 5 / 3,6 | 8 / 8 / 0 | Lv1 | 1174 / 135 | |
| Gallows Hill | 11 | pobeda | 11,4 min | 7 / 5,3 | 8 / 9 / 1 | Lv1 | 2054 / 355 | čudovišta max Lv3 |
| Wolfvale | 11 | pobeda | 23,9 min | 8 / 4,7 | 14 / 25 / 11 | Lv2 | 5543 / 1931 | nepouzdano (greška u `_plan_now` tokom partije) |
| Stonebridge | 11 | poraz | 5,0 min | - | 0 / 6 / 6 | Lv1 | 900 / 8 | ubice: trol 4, wyvern 2 |
| Stonebridge | 11, 12 | poraz | 4,3 / 4,6 min | - | 0-1 / 5-6 / 5 | Lv1 | | nepouzdano (ista greška), isti ishod |
| King's Rest | 11 | pobeda | 18,7 min | 6 / 4,4 | 14 / 14 / 0 | Lv2 | 4165 / 1520 | čudovišta max Lv8 (zmaj) |
