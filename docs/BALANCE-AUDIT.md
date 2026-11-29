# Balans i ekonomija: nezavisna revizija (2026-11-29)

Ovo je samo izveštaj. Kod, konfiguracija i ostali dokumenti nisu menjani. Brojke su izvedene iz
`scripts/config.gd`, `kingdom.gd`, `building.gd`, `hero.gd`, `monster.gd`, `worker.gd`,
`difficulty.gd`, `main.gd` i `scripts/maps/*.gd`, i to iz stanja na dan revizije. Paralelno se
dodaje novi sadržaj (Knight, Berserker, Monk, Wyvern, Bandit Archer, Forest Spirit, močvara, bossovi
Bone Abbot, Bog Mother i Three-Headed Dragon) i menjaju se mape, pa su i ti delovi obuhvaćeni, ali
pojedine brojke mogu već da se razlikuju.

Metod: najveći deo su formule i proračuni na papiru (model u Python-u, verna kopija formula iz
koda za nivoe heroja i čudovišta). Igra je pokrenuta samo za `--probe-power` i za 6 kratkih
headless autoplay partija, kao provera reda veličine. Autoplay je bot, a ne čovek: njegovi
rezultati govore o tempu, ali ne i o tome šta je optimalno.

---

## 1. Rezime (najvažniji nalazi)

**1. Zlato nije retko, a heroji nisu malobrojni.** Prihod zamka je 3/5/8 g/s, odnosno
180/300/480 g/min. Prva puna gilda (200 + 4 × 110 = 640g) je plaćena za 0-63 s, a na teškim mapama
odmah, jer početnih 700g pokriva ceo iznos. Kapacitet heroja raste sa 8 (zamak Lv1) na 16 (Lv2), a
zatim na 40-60 kad zamak Lv3 otključa druge gilde. Nema održavanja vojske (upkeep), pa ni cene za
držanje mnogo heroja. To se direktno kosi sa odlukom „heroji su vredni i malobrojni“.

**2. Pijaca nema ograničenje i to je dominantna strategija.** Pijaca košta 200g i donosi +2 g/s,
pa se isplati za 100 s. Broj pijaca nije ograničen, a svaka nova zgrada još i proširuje zonu
gradnje. Druga pijaca (+2 g/s za 200g) je bolja od nadogradnje postojeće (+1 g/s za 200g, odnosno
350g). Pet pijaca daje 15 g/s, skoro dvostruko više od zamka Lv3. Isto važi za kule: nemaju
ograničenje ni rast cene. Majesty ovo rešava tako što svaka sledeća zgrada iste vrste košta više.

**3. Petlja zlata se gasi u drugoj polovini partije.** Herojima je jedini trošak oprema: 2 slota ×
3 tier-a, ukupno 520g po heroju, plus 1 napitak. Kad to pokupuju, gomilaju zlato (Troll Bridge se
završio sa 2538g u riznici). Porez je bio 1-8% prihoda na kratkim mapama, a 32% tek posle
30 minuta. Za kasnu igru nema korisnog troška ni za igrača ni za heroje.

**4. Nivoi heroja u kampanji staju na 3-6 i bossovi skoro ne daju XP.** XP od ubistva pada za 30%
po nivou razlike (`XP_BELOW`), pa heroj Lv5 od čudovišta Lv1-2 dobija 10% XP-a. Čudovišta u kampanji
su Lv1-5, tako da napredak skoro u potpunosti zavisi od uništenih jazbina (150 XP). Sposobnosti sa
nivoa 7 i 9 se u kampanji praktično ne vide. Bossovi se rađaju na nivou 1 (`boss_level`
podrazumevano 1, bez rasta i bez težine), pa Wolf King daje XP kao vuk Lv1. To je 10 XP, a heroju
Lv5 samo 1 XP.

**5. Krive snage odstupaju od cilja iz PLAN-a, a duge random mape ne mogu da traju 15-20 h.**
Cilj je da heroj Lv20 vredi 15-20 heroja Lv1, što je indeks snage 225-400. Warrior (224), Ranger
(288) i Rogue (195) su u cilju. Mage je na 823 (probe: pobeđuje 87 Mage-a Lv1), Monk na 679, Knight
na 467. Čudovišta rastu 1,40× po nivou iznad 10 i ne staju na 20. Jazbine na random mapama
dostignu vrh (+20 nivoa) za oko 67 min, a talasi rastu bez ograničenja do Lv30 za oko 2 h. Posle
toga čudovište Lv30 pobeđuje heroja Lv20 1 na 1, a talasi od 10-11 takvih čudovišta stižu na svakih
160 s. Igra od 15-20 h u tom modelu nije moguća.

**Još nalaza visokog prioriteta** (detalji u odeljku 6):
- `undead`, `holy` šteta i „Mage ignoriše fizički otpor“ ne rade ništa. Nijedno čudovište osim
  Bone Abbot-a nema `resist`, a `undead` se u kodu nigde ne čita.
- Nadogradnje Temple i Wizard Tower na Lv2 i Lv3 daju samo HP zgrade. To su mrtve opcije.
- Gilda Lv4 (700g za +1 mesto) je mrtva čim postoji druga gilda (400g za +4 mesta).
- Berserker (160g) je jači od Knight-a (240g) već na Lv1.
- Prokletstvo Bog Hag-a (−4 oklopa) nema efekta u kampanji, jer heroji tamo imaju oklop 0.
- Workeri skraćuju sva navedena vremena oko 2,5 puta (90 s postaje 36 s), pa vremena u tabelama
  daju pogrešnu sliku.

**Pet najvažnijih predloga** (detalji u odeljku 6):
1. Rastuća cena za kopije iste zgrade (pijaca, kula) i ograničenje broja pijaca po nivou zamka.
2. Upkeep: prihod zamka pada iznad praga heroja ili regrutacija poskupljuje sa brojem živih heroja.
3. Odgovarajući trošak za kasnu igru: Rite of Return, Golden Banner, oprema Lv4-6, usluge hrama.
4. XP: blaži `XP_BELOW` (0,3 → 0,15), XP jazbine raste sa nivoom jazbine, XP bossa je fiksni bonus
   koji se deli, a boss nasleđuje rast jazbina i težinu.
5. Za duge mape snaga treba da zavisi od zone, a ne samo od vremena: talasi sa ograničenjem nivoa
   (npr. prosečan nivo heroja + 2), a skok iznad 20 rezervisan za bossove i elitne zone.

---

## 2. Ekonomija

### 2.1 Izvori prihoda

| Izvor | Formula / vrednost | Ko dobija | Napomena |
|---|---|---|---|
| Zamak Lv1/2/3 | 3 / 5 / 8 g/s | kraljevstvo | 180 / 300 / 480 g/min |
| Pijaca Lv1/2/3 | +2 / +3 / +4 g/s | kraljevstvo | **bez ograničenja broja** |
| Ubistvo (bilo ko) | 5g | kraljevstvo | ne raste sa nivoom čudovišta |
| Nagrada čudovišta | `gold_reward × (1 + 0,5 × (lvl − 1))` | heroj ubica | zlato nastaje „ni iz čega“ |
| Uništena jazbina | 100g + nagrada | heroj | |
| Krčma (odmor) | heroj plaća 1,5 g/s, porez 60/75/90% | kraljevstvo | 0,9-1,35 g/s po heroju |
| Piće | 1 g/s, isti porez | kraljevstvo | uglavnom Rogue |
| Kovačnica i napici | 50% cene (`SHOP_TAX`) | kraljevstvo | ostalih 50% nestaje |
| Nepreuzeta nagrada | 100% povrat | kraljevstvo | ubica nije heroj, npr. kula |
| Monk | nagrada i nagrada za ubistvo idu u riznicu | kraljevstvo | novi izvor prihoda (Monastery) |
| Plen pale Priestess | zlato iz kese ide u riznicu | kraljevstvo | |
| Ukradeno zlato (bandit) | vraća se ubici ili riznici | | |

### 2.2 Troškovi

| Trošak | Iznos | Vreme (bez / sa 2 workera) |
|---|---|---|
| Zamak → Lv2 / Lv3 | 300 / 600 | 90 / 180 s → ~36 / ~65 s |
| Gilde (W/T/R/Temple/Wizard) | 200 / 180 / 250 / 260 / 320 | 8-12 s → 3-5 s |
| Gilde (Monastery/Berserker/Knight) | 200 / 300 / 380 | 9-14 s |
| Druga gilda | ×2 | |
| Nadogradnje gilde Lv2/3/4 | ~250 / ~450 / ~700 | 60 / 120 / 180 s → 24 / 48 / 72 s |
| Kula | 150, +150, +300 | 6 s |
| Pijaca | 200, +200, +350 | 8 s |
| Kovačnica | 250, +250, +450 | 9 s |
| Heroji | 80 (Monk) do 240 (Knight) | 12-25 s, jedan po jedan, red od 3 |
| Nagrade | 25/50/100/200/400, sabiraju se | |
| Zastavica istraživanja | 50 (cela suma ide heroju) | |
| Oprema (plaća heroj) | 40/80/140 po slotu, 2 slota | |
| Napitak (plaća heroj) | 15/25/40, nosi najviše 1 | |

Napomena o vremenima: `work_multiplier` je 1 + 1 + 0,5 + 0,25 za workere na istom gradilištu.
Zamak Lv1 ima 2 workera (×2,5), Lv2 ima 3 (×2,75), Lv3 ima 4 (×2,875). Workeri uzimaju najbliži
posao, pa se u praksi skupe na jedno gradilište. Sve vreme izgradnje i nadogradnje je zato realno
oko 2,5 puta kraće od broja u tabeli. Obuka heroja ne zavisi od workera.

### 2.3 Petlja zlata

```
kraljevstvo --nagrade, zastavice--> heroji <--nagrada čudovišta, 100g jazbine (novo zlato)
     ^                                 |
     |  porez krčme 60-90%             | troše: krčma, kovačnica, pijaca
     |  kovačnica i pijaca 50%         v
     +------------------------- prodavnice ---> 10-50% nestaje (odliv)
                                       |
                    neiskorišćeno zlato: gomila se kod heroja; kesa plena kad heroj pogine
```

- Nagrada je zapravo jeftinija nego što izgleda: ako heroj potroši zlato u gradu, 50-90% se vrati.
  To važi samo dok heroj ima šta da kupi.
- Herojima je plafon troška oko 520g opreme + napitak + odmor. Kad heroj Lv5+ ima tier 3 opremu,
  svaka nagrada je čist odliv i ne vraća se kroz porez. To nije loše samo po sebi, jer odliv koči
  snowball, ali posledica je da u kasnoj igri porez opada, a zlato se gomila u riznici, jer igrač
  nema na šta da ga troši.
- Zamak leči besplatno 4 HP/s, a krčma 6-14 HP/s za 1,5 g/s. Heroj sa manje od 10g se leči
  besplatno, pa siromašni heroji ne učestvuju u petlji.

### 2.4 Prihod u minutu po nivou zamka

| Faza | Zamak | + 1 pijaca | + 2 pijace Lv1 | + 5 pijaca Lv1 |
|---|---|---|---|---|
| Lv1 (Keep) | 180 | nije dostupno | nije dostupno | nije dostupno |
| Lv2 (Castle) | 300 | 420 (L1) / 480 (L2) / 540 (L3) | 540 | 900 |
| Lv3 (Stronghold) | 480 | 600-720 | 720 | 1080 |

Isplativost investicije (zlato / dodatni g/s):

| Investicija | Cena | +g/s | Isplata |
|---|---|---|---|
| Pijaca Lv1 (nova) | 200 | +2 | **100 s** |
| Pijaca → Lv2 | 200 | +1 | 200 s |
| Pijaca → Lv3 | 350 | +1 | 350 s |
| Zamak → Lv2 | 300 | +2 | 150 s (+36 s gradnje) |
| Zamak → Lv3 | 600 | +3 | 200 s (+65 s gradnje) |

Partija traje 6-30 minuta, a svaka investicija u prihod se isplati za 2-6 minuta. Zato nema
stvarne dileme „prihod ili vojska“: prihod uvek pobeđuje. Tako nastaje snowball.

### 2.5 Vreme do ključnih tačaka (model)

Pretpostavke: samo prihod zamka, nema nagrada, 2-3 workera, cene iz `config.gd`.

| Mapa (početno zlato) | Gilda + 4 Warrior-a (640) | Zamak Lv2 (+krčma, 300) | Zamak Lv3 | Gilda Lv4 |
|---|---|---|---|---|
| Green Valley (450) | ~63 s | nije dostupno (max Lv1) | nije dostupno | nije dostupno |
| Howling Hills (480) | ~53 s | ~4,2 min | nije dostupno | nije dostupno |
| Spider Woods (560) | ~27 s | ~3,5 min | nije dostupno | nije dostupno |
| Troll Bridge / Gallows (600) | ~13 s | ~3,3 min | ~7,5-8,5 min | nije dostupno |
| Wolfvale / Stonebridge (700) | 0 s | ~2,9 min | ~7-8 min | nije dostupno |
| King's Rest (700) | 0 s | ~2,9 min | ~7-8 min | ~10-11 min |

Zamak Lv3 traži 4 zgrade, od kojih je jedna na Lv2, i još 600g: blacksmith 250 + pijaca 200 +
nadogradnja gilde 250 + 600 ≈ 1300g uz 5-7 g/s. Zamak Lv2 traži samo 2 zgrade.

Poređenje sa autoplay rezultatima (tempo):

| Mapa | Ishod | Vreme | Prihod / porez | Nivo heroja (avg / max) | Heroji (živi / regrutovani / pali) |
|---|---|---|---|---|---|
| Green Valley, seed 11 | pobeda | 5,8 min | 1045 / 21 (2%) | 3,8 / 5 | 5 / 5 / 0 |
| Green Valley, seed 12 | pobeda | 5,9 min | 1061 / 8 (1%) | 3,5 / 5 | 6 / 6 / 0 |
| Howling Hills, seed 11 | pobeda | 6,5 min | 1176 / 69 (6%) | 3,1 / 5 | 8 / 8 / 0 |
| Howling Hills, seed 12 | pobeda | 9,3 min | 1666 / 135 (8%) | 3,6 / 6 | 8 / 9 / 1 |
| Troll Bridge, seed 11 | isteklo vreme, 1 jazbina ostala | 30 min | 8484 / 2689 (32%) | 3,7 / 6 | 12 / 19 / 7 |
| King's Rest, seed 11 | poraz | 14,6 min | 2625 / 127 (5%) | 3,0 / 3 | 2 / 11 / 9 |

Zaključak: lake mape traju oko 6 minuta, a backlog cilja 10-20 min. Bot na Howling Hills nijednom
nije nadogradio zamak, jer je pobedio pre toga, pa se nova stvar sa te mape (Lv2) i ne koristi.
King's Rest je pao: bot nije uspeo da nadogradi zamak dok je bio pod pritiskom 8 jazbina i talasa.
Mape se upravo menjaju, pa ovo treba ponoviti na finalnoj verziji.

### 2.6 Dominantne strategije, mrtve opcije i snowball

| Tip | Stavka | Zašto |
|---|---|---|
| Dominantno | Masovne pijace na zamku Lv2+ | isplata 100 s, bez ograničenja, bolje od svake nadogradnje |
| Dominantno | Zamak Lv2 i Lv3 čim je moguće | isplata 150-200 s, mali uslovi |
| Dominantno | Regrutacija pre opreme | Lanchester: peti heroj uz četiri daje ×1,56 snage za 110g |
| Mrtvo | Temple i Wizard Tower Lv2/Lv3 | nemaju `ability`, samo HP zgrade (275 i 475g) |
| Mrtvo | Gilda Lv4 kad je moguća druga gilda | 700g za 1 mesto naspram 400g za 4 mesta |
| Mrtvo | Pijaca Lv2/Lv3 kao prihod | druga pijaca daje duplo više za istu cenu |
| Skoro mrtvo | Zastavica od 50g za veterane | heroj Lv6+ ignoriše nagrade ispod 75g (`min_bounty`) |
| Skoro mrtvo | Nagrada od 100g za heroje Lv8+ | prag je 125g, a koraci UI-ja su 25/50/100/200/400 |
| Rizik od gladovanja | Početak bez gilde | nema: zlato za prvu gildu je skoro uvek odmah tu |
| Snowball | Pijace + zamak, bez upkeep-a i bez rastuće cene | nema kočnice osim talasa |

---

## 3. Snaga heroja

### 3.1 Brojke po nivoima (model po formulama iz `hero.gd`, bez opreme i sposobnosti gilde)

HP / šteta po udarcu (sa expertise) / pauza između napada / oklop, i indeks snage
`HP × DPS` (meren naspram udarca od 10) u odnosu na Lv1. Cilj iz PLAN-a: Lv20 ≈ 15-20 heroja Lv1,
što je po Lanchester-u indeks oko 225-400.

| Klasa | Lv1 | Lv5 | Lv10 | Lv11 | Lv15 | Lv17 | Lv20 | Indeks Lv20 | Probe: Lv20 pobeđuje N Lv1 |
|---|---|---|---|---|---|---|---|---|---|
| Warrior | 130/14/1,00 | 198/21/0,61 | 288/30/0,61 | 310/32/0,42 | 447/48/0,42 | 618/82/0,42 | 784/90/0,35/5,0 | **×224** | 37 |
| Rogue | 85/18/0,80 | 113/29/0,80 | 148/45/0,80 | 162/61/0,67 | 218/98/0,67 | 246/224/0,67 | 288/269/0,42/5,0 | ×195 | 21 |
| Ranger | 90/11/1,30 | 139/17/0,79 | 203/26/0,79 | 219/27/0,79 | 361/41/0,56 | 450/72/0,56 | 571/86/0,56/6,0 | ×288 | 44 |
| Priestess | 80/6/1,50 | 123/12/1,50 | 179/20/1,50 | 193/25/1,50 | 280/35/1,50 | 353/46/1,50 | 497/50/1,50/5,0 | ×103 | 26 |
| Mage | 70/16/1,80 | 94/33/1,80 | 124/50/1,80 | 136/73/1,80 | 208/113/1,80 | 232/221/1,80 | 268/265/1,38/10 | **×823** | **87** |
| Knight (novo) | 160/16/1,10 | 237/23/1,10 | 338/39/1,10 | 362/41/0,79 | 586/70/0,79 | 871/117/0,79 | 1081/126/0,63/8,0 | **×467** | ne postoji |
| Berserker (novo) | 150/20/1,00 | 260/28/0,67 | 370/38/0,67 | 396/48/0,51 | 564/72/0,51 | 880/128/0,51 | 1098/140/0,41/6,0 | ×312 (bez besa) | ne postoji |
| Monk (novo) | 100/9/0,70 | 155/19/0,70 | 227/28/0,70 | 245/30/0,47 | 404/59/0,47 | 605/78/0,47 | 755/83/0,36/8,0 | **×679** | ne postoji |

Mage-ov indeks ne uključuje AoE (u probe-u je AoE uključen, pa je odstupanje još veće).

Zapažanja:
- Skok na Lv5 (Extra Attack ×1,65) je veliki za Warrior-a i Ranger-a (×3,7-4), a za Rogue-a mali
  (×2,1). Rogue dobija Sneak Attack samo kad se meta već bori sa drugim herojem.
- Skokovi na 11/13/17 su postignuti, a skok na 17 je najveći (+25-50% štete), kako je i planirano.
- Mage: `damage_mult` se množi kroz 5 osobina (1,25 × 1,4 × 1,3 = ×2,28), uz expertise ×2 i
  meteor. Zato daleko premašuje cilj.
- Monk: tri `damage_mult` (1,3 × 1,4) + ×1,5 i ×1,3 brzine + oklop 8. Za heroja od 80g koji je
  zamišljen kao „jeftini branitelj“ to je previše.

### 3.2 Isplativost klasa (Lv1, snaga = HP × DPS)

| Klasa | Cena | Obuka | Snaga Lv1 | Snaga / zlato | Snaga / s obuke | Napomena |
|---|---|---|---|---|---|---|
| Warrior | 110 | 15 s | 1820 | 16,5 | 121 | referenca |
| Rogue | 125 | 12 s | 1912 | 15,3 | 159 | beži od 2+ čudovišta |
| Ranger | 145 | 14 s | 761 | **5,3** | 54 | domet i kiting nisu uračunati; Volley ×3 u grupi |
| Priestess | 150 | 20 s | 320 | 2,1 | 16 | podrška: vrednost je lečenje (7,5 HP/s) |
| Mage | 170 | 22 s | 622 | 3,7 (oko 11 sa AoE na 3 mete) | 28 | |
| Knight | 240 | 25 s | 2327 | **9,7** | 93 | brz (85), juriš ×2 |
| Berserker | 160 | 18 s | 3000 | **18,8** | 167 | bes do +100%; jači od Knight-a |
| Monk | 80 | 12 s | 1285 | 16,1 | 107 | + nagrade idu u riznicu |

- **Ranger** je najslabiji po zlatu među borcima (3× ispod Warrior-a). Vredi tek uz Volley (gilda
  Lv3) i protiv letača i razbijača.
- **Knight naspram Berserker-a**: Berserker je jeftiniji i jači. Knight ima samo brzinu, juriš i
  „defender“ ulogu. Predlog: Knight 200g i HP 180, ili Berserker 200g.
- **Monk** je jeftin, jak, a pri tome i izvor prihoda. Monastery je onda bolji izbor od Temple-a,
  osim ako Temple ne dobije sposobnosti (vidi 4.1).

### 3.3 Oprema i napici

| Oprema | Cena (kumulativno) | Warrior Lv1 | Priestess Lv1 | Warrior Lv20 |
|---|---|---|---|---|
| Oružje T1/T2/T3 | 40 / 120 / 260 | +21% / +43% / +71% štete | +50% / +100% / **+167%** | +3% / +7% / +11% |
| Oklop T1/T2/T3 | 40 / 120 / 260 | +12% / +27% / +46% HP | +19% / +44% / +75% | +2% / +4% / +8% |
| Pun T3 komplet | 520 | snaga ×2,5 | ×4,7 | ×1,2 |

- Fiksni bonusi daju najviše slabim heroima niskog nivoa (Priestess, Mage sa AoE), a na epskim
  nivoima ne znače skoro ništa. Na velikim mapama posle oko 30 minuta oprema prestaje da bude
  trošak i porez nestaje. Faza 4 (predmeti do Lv20) je ovde neophodna, a ne opciona.
- **Greška u redosledu**: `buy_from` dodaje štetu i HP opreme direktno u `damage` i `max_hp`.
  `_level_up` zatim te vrednosti množi sa `STAT_BOOST` i `damage_mult`/`hp_mult`. Oprema kupljena pre
  nivoa 4/5/11/17 se tako uvećava, a kupljena posle ne. Ista oprema vredi različito zavisno od
  trenutka kupovine. Predlog: čuvati osnovne vrednosti i bonuse odvojeno.
- Napitak: 40 HP za 15g (2,7 HP/g), 60 za 25 i 80 za 40 (2 HP/g). Heroj nosi samo 1 i kupuje
  najbolji koji može da plati. Krčma daje 4 HP/g, a zamak je besplatan. Napitak je vredan samo zato
  što se pije usred borbe. Mali trošak, mali porez.

### 3.4 Tempo nivoa

Ubistava čudovišta nivoa M potrebnih za prelaz sa L na L+1 (`XP_ABOVE` 0,25, `XP_BELOW` 0,3,
granice 0,1-2,0):

| Prelaz | Potrebno XP | M1 | M2 | M3 | M5 | M10 | M20 | Jazbina (150) |
|---|---|---|---|---|---|---|---|---|
| 1→2 | 40 | 4 | 2 | 1 | 1 | 1 | 1 | 1 |
| 3→4 | 120 | 30 | 9 | 4 | 2 | 1 | 1 | 1 |
| 4→5 | 160 | **160** | 20 | 8 | 3 | 1 | 1 | 2 |
| 5→6 | 200 | 200 | 100 | 17 | 4 | 1 | 1 | 2 |
| 8→9 | 320 | 320 | 160 | 107 | 64 | 3 | 1 | 3 |
| 10→11 | 800 | 800 | 400 | 267 | 160 | 8 | 2 | 6 |
| 15→16 | 2500 | | | | 500 | 250 | 7 | 17 |
| 19→20 | 4500 | | | | 900 | 450 | 18 | 30 |

- U kampanji su čudovišta Lv1-2, uz +1-2 od rasta jazbina, +1 za elitnu jazbinu i spori rast nivoa
  talasa. Zato je ubijanje posle nivoa 4 skoro bez XP-a i napredak dolazi od jazbina. Mapa sa 5
  jazbina daje oko 750 XP heroju koji je prisutan kod svake, što je otprilike Lv5-6. Isto pokazuje
  i autoplay (max 5-6). Osobine sa nivoa 7 i 9 i ponos veterana na Lv7+ se u kampanji skoro ne
  vide.
- XP od ubistva dobija samo ubica (Priestess pola). Tenk koji prima udarce ostaje iza Rogue-a i
  Mage-a koji zadaju poslednji udarac. Warcraft III deli XP među herojima u blizini.
- Boss na nivou 1 daje 10 XP (heroju Lv5 samo 1 XP). Najveći događaj mape skoro ne donosi napredak.

---

## 4. Snaga čudovišta

### 4.1 Rast po nivou

Do Lv10: +30% HP i +25% štete po nivou (linearno). Od 11: ×1,2 HP i ×1,17 štete po nivou, plus
0,6 oklopa. Snaga (HP × šteta) raste ×1,40 po nivou: od M10 do M20 je to ×29,7, a od M20 do M30
još ×29,7. Heroj od L10 do L20 raste oko ×29 (Warrior). **Do 20 se krive poklapaju, a iznad 20
heroj više ne raste.**

| Vrsta | M1 HP/štete | M5 | M10 | M20 | M30 | Zlato M1 → M30 |
|---|---|---|---|---|---|---|
| Wolf | 28 / 5 | 61 / 10 | 103 / 16 | 641 / 78 | 3971 / 375 | 8 → 124 |
| Bandit | 50 / 6 | 110 / 12 | 185 / 20 | 1145 / 94 | 7092 / 451 | 14 → 217 |
| Cave Troll (regen 3/s) | 160 / 14 | 352 / 28 | 592 / 46 | 3665 / 219 | 22695 / 1051 | 30 → 465 |
| Skeleton | 55 / 8 | 121 / 16 | 203 / 26 | 1260 / 125 | 7801 / 601 | 14 → 217 |
| Wraith (domet, ignoriše oklop) | 70 / 11 | 154 / 22 | 259 / 36 | 1603 / 172 | 9929 / 826 | 22 → 341 |
| Dire Wolf | 90 / 10 | 198 / 20 | 333 / 32 | 2061 / 156 | 12766 / 751 | 25 → 387 |
| Wild Boar | 110 / 12 | 242 / 24 | 406 / 39 | 2520 / 187 | 15603 / 901 | 22 → 341 |
| Ghoul | 45 / 7 | 99 / 14 | 166 / 23 | 1030 / 109 | 6383 / 526 | 12 → 186 |
| Wyvern (novo) | 160 / 15 | 352 / 30 | 592 / 49 | 3665 / 234 | 22695 / 1126 | 35 → 542 |
| Bandit Archer, Forest Spirit, Drowner, Bog Hag, Leech, Toad (novo) | 40-90 / 4-9 | | | | | 10-22 |

Probe (čudovište nivoa M protiv Warrior-a nivoa min(M, 20), 1 na 1):

| Vrsta | M1 | M5 | M10 | M15 | M20 | M25 | M30 |
|---|---|---|---|---|---|---|---|
| Wolf | heroj (91%) | heroj | heroj | heroj | heroj | heroj (10%) | **čudovište** |
| Bandit | heroj | heroj | heroj | heroj | heroj | čudovište | čudovište |
| Skeleton | heroj | heroj | heroj | heroj | heroj | čudovište | čudovište |
| Dire Wolf | heroj (50%) | heroj (44%) | heroj (54%) | heroj (32%) | heroj (9%) | čudovište | čudovište |
| Cave Troll | heroj (17%) | heroj (7%) | heroj (24%) | **čudovište** | **čudovište** | čudovište | čudovište |

Cave Troll i Wyvern su jači od pravila „čudovište M ≈ heroj M“. Troll je razbijač i to je u redu,
ali za M15+ ga treba posebno obeležiti, na primer kao elitu.

### 4.2 Jazbine, talasi i bossovi

- **Nivo jazbine I-III**: +50% HP jazbine, +1 nivo čudovišta i +1 živo čudovište po nivou.
- **Rast jazbina**: svakih `den_growth_interval` (160-200 s) svi spawn-ovi dobijaju +1 nivo, do
  `den_growth_cap` (kampanja 1-2, random 20). U kampanji pritisak raste samo kratko, zatim staje.
- **Talasi**: veličina `size + growth × n` je ograničena (`size_cap` 7-11). **Nivo**
  `level + level_growth × n + den_growth` nije ograničen, osim na 30. Na random mapi (interval
  160 s, rast 0,6) nivo 30 se dostiže za oko 45 talasa, odnosno oko 2 h.
- **Bossovi**: `boss_level` je podrazumevano 1 i ne dobija `den_growth` ni nivoe od težine. Izuzetak
  je zmaj (28, a 30 na Extra Hard).

| Boss | Nivo (danas) | HP | Šteta | Zlato | XP za heroja Lv5 | Komentar |
|---|---|---|---|---|---|---|
| Wolf King | 1 | 900 | 22 | 300 | 1 | 4 heroja Lv5 (~35 DPS svaki) ga obore za oko 7 s, a zatim stiže 6 dozvanih vukova |
| Bandit Lord | 1 | 1300 | 26 | 400 | 1 | beži na 50%, u jazbini se leči 1%/s 90 s, pa se vraća skoro pun |
| Bone Abbot (novo) | 1 | 1100 | 18 (domet, ignoriše oklop) | 400 | 1 | −40% od fizičke štete |
| Bog Mother (novo) | 1 | 1600 | 20 + DoT | 500 | 1 | 4 faze dozivanja |
| Three-Headed Dragon (novo) | 28 | **25.611** | **768** po udaru, 1,8 s, plamen u konusu | 2000 | | Warrior Lv20 ima 784 HP: jedan udarac. 8 heroja Lv20 ga ubija oko 30 s (letač: melee 50%) |

Na random mapama sa rastom jazbina do +20 boss nivoa 1 je najslabije stvorenje u svojoj jazbini.
Zmaj je, s druge strane, matematički skoro nepobediv: na Lv28 je oko ×50.000 snage zmaja Lv1, a
igrač dobija najviše 14 gilda i heroje do Lv20. Brojke bossova moraju da se vežu za nivo zone ili
da imaju sopstvenu tabelu, a ne opštu formulu ×1,40 po nivou.

### 4.3 Nagrada naspram opasnosti

- Zlato čudovišta raste linearno (+50% po nivou), a opasnost eksponencijalno (×1,40). Na M20 Wolf
  daje 84g, a nosi oko 1000× više snage od M1. Heroji na velikim mapama zato zarađuju relativno sve
  manje, ali sa tier 3 opremom i ne trebaju im pare. Nagrade za ubistvo nemaju ulogu u kasnoj igri.
- Kraljevstvo dobija fiksno 5g po ubistvu, bez obzira na nivo i bossa.
- Ponos veterana (25g × (nivo − 3)) ne zavisi od nivoa mete: heroj Lv10 ignoriše nagradu od 150g i
  na bossu. Prag bi trebalo porediti sa vrednošću mete, a ne samo sa sumom.

### 4.4 Ko koga prestiže u vremenu

| Faza | Kampanja | Random L/XL (`den_growth_cap` 20) |
|---|---|---|
| 0-5 min | čudovišta Lv1-2, heroji Lv1-3: jednaki | isto |
| 5-15 min | heroji Lv3-6 prestižu čudovišta Lv2-4 (rast je ograničen): čišćenje mape | jazbine +3-5, heroji Lv5-8: jednaki |
| 15-60 min | sporo čišćenje preostalih jazbina, mnogo praznog hoda | jazbine do +20 (oko 67 min), heroji Lv10-15 zavise od XP-a jazbina |
| 1-2 h | | talasi Lv25-30 jači od heroja Lv20 (heroj ne raste): neizbežan poraz |
| 2-20 h | | nije moguće sa trenutnim formulama |

---

## 5. Zgrade

### 5.1 Cena i korist po nivou

| Zgrada | Lv1 | Lv2 | Lv3 | Lv4 | Ocena |
|---|---|---|---|---|---|
| Warriors' Guild | 200: 4 mesta | 250: Shield Wall (−25% štete, ×1,33 efektivnog HP-a) | 450: Cleave 50% | 700: +1 mesto | Lv2 odlična; Lv4 slaba |
| Tavern | 180: Rogue + odmor 6 HP/s, porez 60% | 220: 9 HP/s, 75%, Backstab (25% ×3 = +50% DPS) | 400: 12/s, 90%, Vanish | 650: +1 | dobra; ekonomska i borbena |
| Rangers' Guild | 250 | 275: Eagle Eye (+30 dometa, +70 vida) | 475: Volley 3 mete (do ×3 u grupi) | 700 | Lv3 obavezna, inače je Ranger slab |
| Temple | 260 | **275: ništa** | **475: ništa** | 700 | Lv2/Lv3 mrtve |
| Wizard Tower | 320 | **300: ništa** | **500: ništa** | 750 | Lv2/Lv3 mrtve |
| Monastery (novo) | 200 | 225: aura +1 HP/s | 425: +20% štete | 650 | jeftinija i korisnija od Temple-a |
| Knights' Hall (novo) | 380 | 350: juriš +50% | 550: +3 oklopa | 800 | |
| Berserker Lodge (novo) | 300 | 300: +15% štete | 500: bes +50% | 750 | |
| Blacksmith | 250: T1 | 250: T2 | 450: T3 | | herojima bitna, ekonomski tek oko 50% povraćaja |
| Marketplace | 200: +2 g/s, napici | 200: +1 g/s | 350: +1 g/s | | Lv1 dominantan, više kopija bolje od nadogradnje |
| Guard Tower | 150: 5,3 DPS, 300 HP | 150: 10 DPS | 300: 18 DPS | | bez ograničenja; 0,035 DPS/g naspram Warrior-a 0,127 |
| Zamak | 3 g/s | 300: 5 g/s, +1 worker | 600: 8 g/s, druge gilde | | isplata 150-200 s |

### 5.2 Nivoi zamka (tier)

| | Lv1 Keep | Lv2 Castle | Lv3 Stronghold |
|---|---|---|---|
| Cena / vreme (sa workerima) | | 300 / ~36 s | 600 / ~65 s |
| Uslov | | 2 zgrade | 4 zgrade, 1 na Lv2 |
| Cena u sekundama prihoda prethodnog nivoa | | 100 s | 120 s |
| Mesta za heroje (max) | 8 | 16 (W, T, R, Temple/Monastery) | 28 prvih + do 28 drugih gilda, +1 po gildi Lv4 (do ~58) |

AoE II traži redom 500, 1000 i 1800 resursa, a svako doba košta nekoliko minuta prihoda i traje
oko 2-3 minuta istraživanja. Kod nas tier košta manje od 2 minuta prihoda, gradi se za 36-65 s i
isplati se sam. Tier zato nije odluka, nego obavezan prvi korak. Najveći problem je skok mesta na
Lv3 (druge gilde za samo 2× cenu).

### 5.3 Workeri

- Gradnja i nadogradnja su oko 2,5× brže. Popravka je 6 HP/s po workeru. Workera ima 2/3/4.
- Smrt workera je mala kazna: 30 s do zamene i usporena gradnja. To je u redu kao „ukus“
  igre, ali sva navedena vremena u tabelama treba razumeti kao „bez workera“.

### 5.4 Temple naspram Monastery-ja (isključivi)

| | Temple / Priestess | Monastery / Monk |
|---|---|---|
| Cena zgrade / heroja | 260 / 150 | 200 / 80 |
| Uloga | prati heroje, leči 7,5 HP/s, spasava od smrti na Lv9 | brani grad, aura 1 HP/s (70 px) |
| Nadogradnje | **ništa** na Lv2/Lv3 | aura +1 HP/s, +20% štete |
| Ekonomija | uzima 25% nagrade izlečenog heroja; plen vraća u riznicu | sve nagrade idu u riznicu (prihod) |
| Lv20 indeks | ×103 | ×679 |

Monastery trenutno dominira na svim osima osim lečenja na terenu. Da bi izbor bio stvaran, Temple
treba da dobije sposobnosti na Lv2/Lv3 (npr. Rite of Return, Blessing +armor, Smite holy ×1,5
protiv undead) i da `holy` i `undead` stvarno rade. Monk-ovi `damage_mult` treba da se smanje.

---

## 6. Problemi i predlozi (rangirano po uticaju)

Format: trenutno → predlog → zašto → očekivani efekat.

| # | Problem | Trenutno | Predlog | Zašto | Efekat |
|---|---|---|---|---|---|
| 1 | Masovne pijace | 200g, bez ograničenja | +50% cene po svakoj sledećoj pijaci (200/300/450); najviše 1/2/3 po nivou zamka | Majesty: zgrade iste vrste poskupljuju | Nadogradnja pijace postaje smislena, snowball je mekši |
| 2 | Nema upkeep-a i kapacitet eksplodira na Lv3 | druga gilda 2× cene, 4 mesta | (a) upkeep: −0,25 g/s prihoda zamka po heroju iznad 8 (Lv1) / 12 / 16; ili (b) regrutacija +10% po živom heroju iste klase; druga gilda 3× cene sa 2 mesta | WC3 upkeep; „heroji vredni i malobrojni“ | Pad heroja i izbor klase opet nešto znače |
| 3 | Petlja zlata se gasi posle opreme T3 | ~520g troška po heroju | Faza 4 (predmeti do Lv20) što ranije; usluge za heroje: hram (Rite of Return 40g × nivo, blagoslov), krčma Lv3 „ale +10% štete 60 s“; igraču Golden Banner (100-200g) | Majesty: heroji troše u gradu, porez je sink i izvor | Porez je 15-30% prihoda i kasnije u igri; riznica se ne gomila |
| 4 | Previše strm XP | `XP_BELOW` 0,3, granica 0,1 | 0,15 i granica 0,2; `XP_DEN` = 150 × nivo jazbine × (1 + 0,5 × den_growth); deljenje XP-a ubistva 50/50 sa herojima u 300 px | kampanja cilja do Lv10; WC3 deli XP | Heroji Lv6-8 na kraju srednjih mapa, Lv9-10 u finalu |
| 5 | Boss je Lv1 i ne daje XP | `boss_level` 1, XP = 10 × nivo | boss = max nivo jazbine + 2 (+ težina); fiksni XP bossa 300-600 deljen u 450 px; zlato kraljevstvu 50-100g (backlog) | najveći događaj treba i najviše da nagradi | Boss je vrhunac mape; random mape dobijaju smislene bossove |
| 6 | Neograničeni nivoi talasa na dugim mapama | `level_growth` × n, do 30 | nivo talasa ≤ prosečan nivo heroja + 2 (ili nivo zone); iznad 20 samo elite i bossovi | snaga po vremenu ne odgovara igri od 15-20 h | Duge mape su igrive, a pritisak ostaje |
| 7 | Mage, Monk i Knight iznad cilja na Lv20 | ×823 / ×679 / ×467 | Mage: Fireball ×1,4 → ×1,2, Inferno ×1,3 → ×1,15; Monk: Quivering Palm ×1,4 → ×1,2, Palm Strike ×1,3 → ×1,15; Knight: Paladin's Oath dmg ×1,25 → ×1,1 | cilj iz PLAN-a je ×225-400 | Sve klase u istom pojasu; uloga, a ne sirova snaga, odlučuje izbor |
| 8 | `undead`, `holy`, „ignoriše fizički otpor“ ne rade | polja se ne čitaju | holy ×1,5 protiv `undead`; Wraith `resist.physical` 0,4-0,5; Skeleton `armor` 2 | backlog matrica kontri | Mage, Priestess i Monk dobijaju jasne kontra-uloge na Gallows Hill |
| 9 | Temple i Wizard Tower Lv2/Lv3 prazni | samo HP | sposobnosti: Temple (Blessing +2 oklopa / Rite of Return), Wizard (Ignite DoT / +1 Spark meta) | nema razloga za nadogradnju | Izbor nadogradnje postaje stvaran |
| 10 | Gilda Lv4 mrtva | 700g / +1 | 450-500g, ili druga gilda 3× | odnos 1 mesto : 4 mesta | Lv4 je izbor kvaliteta umesto kvantiteta |
| 11 | Berserker > Knight | 160g naspram 240g | Knight 200g, HP 180; ili Berserker 200g | po zlatu Knight 9,7, Berserker 18,8 | Oba imaju mesto |
| 12 | Ponos veterana preskače zastavice | flag 50, prag 75 na Lv6 | prag = 15g × (nivo − 4), samo za monstrume, ne za zastavice i jazbine; ili zastavica 50 + 10 × prosečan nivo | igrač ne zna zašto zastavica stoji | Istraživanje radi i kasnije |
| 13 | Redosled opreme i množitelja | bonus opreme ulazi u ×mult | bonusi opreme odvojeno: (osnova × mult) + oprema | ista oprema vredi različito zavisno od trenutka kupovine | Predvidiva vrednost opreme |
| 14 | Zamak je jeftin tier | 300/600, 2-4 zgrade | 400/900, vreme 120/240 s (pre workera) | AoE: doba je odluka | Pravi izbor „vojska sada ili tier“ |
| 15 | Kule bez ograničenja | 150g | 150 + 40 po sledećoj kuli (backlog) | jeftina odbrana bez heroja | Kule su dopuna, ne zamena za heroje |
| 16 | Curse Bog Hag-a u kampanji | −4 oklopa na herojima sa oklopom 0 | kletva = +25% primljene štete 6 s, ili −30% isceljenja | efekat treba da postoji na svim nivoima | Močvara je opasna i za Lv3-6 |
| 17 | Kratke lake mape | ~6 min (cilj 10-20) | GV: 3 jazbine ili jazbina 900 HP; HH: zamak Lv2 je potreban (npr. jazbina Lv2) | nova stvar sa mape mora da se koristi | Učenje sistema na mapi gde je nastao |
| 18 | Besplatno lečenje u zamku | 4 HP/s za sve | 2 HP/s za heroje Lv5+; ili zamak leči samo do 60% | siromašni heroji ne učestvuju u petlji | Krčma i hram imaju veću ulogu |

Sitnice:
- Ubistvo daje kraljevstvu fiksno 5g. Predlog je 5g × nivo čudovišta / 2, da talasi u kasnijoj
  fazi donose nešto riznici.
- `TAVERN_MIN_GOLD` 10: heroj sa 9g ide u zamak, sa 10g u krčmu. To je u redu.
- Povrat od 100% za otkazanu obuku i 75% za nadogradnju nije exploit.

### Novi sadržaj: gde mu je mesto i šta još fali (placeholderi)

| Stavka | Stanje | Šta treba odlučiti |
|---|---|---|
| Knight, Berserker, Monk | brojke postoje | korekcije iz tačaka 7 i 11; da li Monk-ove nagrade u riznici pravi previše prihoda (računati 10-30g po ubistvu) |
| Bandit Archer, Forest Spirit | brojke postoje (Lv1 40-70 HP) | Forest Spirit ignoriše oklop i stealth 90: kontra treba da bude Ranger (vid) ili Monk, a sada je kontra niko |
| Wyvern | 160 HP, melee prima 35% | jazbina `wyvern_roost` nema tabelu na mapama; zlato 35 je malo za vrstu snage trola |
| Močvara (Drowner, Hag, Leech, Toad) | brojke postoje | Hag leči saveznike 10/3 s: računati sa ×1,3 trajanja borbe; curse (tačka 16) |
| Bone Abbot, Bog Mother | Lv1 | `boss_level` po mapi; XP bossa; zlato kraljevstvu |
| Three-Headed Dragon | Lv28/30 | posebna tabela umesto formule; ciljati oko 8 heroja Lv18-20 sa Priestess, za 60-90 s |
| Oprema za nove klase | deli `GEAR` | Knight i Berserker imaju veliku osnovnu štetu, pa im fiksni +10 vredi manje; razmotriti procentualne bonuse |
| Gilde Lv2/Lv3 za Temple i Wizard | prazne | vidi tačku 9 |
| Predmeti Lv4-6 (Faza 4) | ne postoje | cene oko 250/400/600 po slotu, bonusi oko +15/+30/+50% |
| Nivo zone za duge mape | ne postoji | vidi tačku 6 |

---

## 7. Tempo po mapama

| Mapa | Težina | Početno zlato / grace / prvi talas | Jazbine | Rast (interval / cap) | Talas (veličina → cap, nivo/talas) | Procena |
|---|---|---|---|---|---|---|
| Green Valley | lako | 450 / 90 / 300 s | 2 (700 HP) | 180 / 1 | 3 → 7, +0,4 | Pobeda za ~6 min; pre prvog većeg talasa. Mnogo zlata, malo odluka |
| Howling Hills | lako | 480 / 80 / 210 | 3 | 160 / 1 | 4 → 10, +0,7 | 6-9 min; zamak Lv2 se ne koristi |
| Spider Woods | srednje | 560 / 110 / 300 | 5 (1 elitna) | 200 / 1 | 3 → 8, +0,5 | Temple bez nadogradnji; boar pravi pritisak |
| Troll Bridge | srednje | 600 / 110 / 300 | 5 (1 elitna) | 200 / 1 | 3 → 9, +0,5 | Bot posle 30 min nije gotov (1 jazbina); Lv3 se dostiže, ali je kasni deo igre prazan hod |
| Gallows Hill | srednje | 600 / 110 / 280 | 5 (1 elitna) | 190 / 1 | 4 → 10, +0,6 | Mage nema svoju kontra-ulogu (nalaz 8) |
| Wolfvale | teško | 700 / 130 / 330 | 6 + boss | 200 / 2 | 3 → 11, +0,6 | Wolf King Lv1 je lakši od čopora |
| Stonebridge | teško | 700 / 130 / 330 | 5 + boss | 200 / 2 | 3 → 11, +0,6 | Bandit Lord se vraća skoro pun (1%/s × 90 s) |
| King's Rest | teško | 700 / 130 / 330 | 8-9 + 2 bossa | 200 / 2 | 3 → 11, +0,6 | Bot je izgubio za 14,6 min; pritisak 8 jazbina na samom početku |

Rani deo igre (0-3 min) je brz i bez dileme: gilda, regrutacija, zastavica. U srednjem delu
(3-10 min) odluke postoje (tier, pijaca, nagrade), ali je pijaca uvek tačan odgovor. Kasni deo je
čišćenje i čekanje, sa zlatom bez namene. Na velikim mapama treba uvesti nove ciljeve iz backlog-a
(B2 i B3: faze, rokovi, sporedni ciljevi) i trošak za kasnu igru.

---

## 8. Poređenje sa klasicima

| Princip | Majesty 1/2 | Warcraft III | StarCraft | Age of Empires II | Mi danas | Predlog |
|---|---|---|---|---|---|---|
| Gold sink kroz heroje | heroji kupuju predmete i napitke, deo ide u riznicu; tax collector skuplja porez od zgrada | | | | imamo (kovačnica, pijaca, krčma), ali trošak se brzo iscrpi | više tier-ova i usluga (tačka 3) |
| Rastuća cena kopija | zgrade iste vrste poskupljuju (guardhouse); višestruke pijace Lv1 isplativije od jedne Lv3 | | | | nemamo; pijace i kule su beskonačne | tačke 1 i 15 |
| Kočnica za veliku vojsku | | upkeep: 0-50 hrane 100% prihoda, 51-80 70%, 81-100 40% | supply 8 po depotu, cap 200 | pop cap | samo kapacitet gilde; skok na Lv3 | tačka 2 |
| Pad XP-a od kripova | | kripovi daju 80/70/62/55% XP-a (nivoi 1-4), 0% od nivoa 5; XP se deli među herojima | | | imamo i još strože (−30%/nivo); nema deljenja | tačka 4 (blaže, deljenje) |
| Kriva XP-a | | 200, 500, 900, 1400... (rast +100 po nivou) | | | 40, 120, 240... (+40 po nivou), strmo od 11 | ok; rast je čitljiv |
| Tier / doba kao odluka | palata otključava zgrade; zavisnosti po nivou palate | | tier tehnologija (Lair, Hive) koji košta i traje | Feudal 500F, Castle 800F + 200G, Imperial 1000F + 800G, plus uslov u zgradama; Castle Age traje 2:40 | tier košta <2 min prihoda i sam se isplati | tačka 14 |
| Ekonomija radnika | | radnici rudare (5 po rudniku) | radnik je osnova ekonomije, saturacija po minerala | seljaci su sve | workeri samo ubrzavaju gradnju | zadržati (indie jednostavnost); opcija: tax collector NPC kao vidljiv tok zlata koji može da pogine |
| Kampovi kripova | | rastu po težini i daju predmete | | | jazbine rastu sa vremenom, ne daju predmete | nagrada jazbine: predmet ili blago (Faza 3) |

Šta usvojiti: rastuću cenu kopija (Majesty), meki upkeep (WC3), deljenje XP-a uz falloff (WC3),
tier koji košta i traje (AoE/SC) i porez kao sink sa više nivoa (Majesty).

Šta izbegavati: složenu ekonomiju radnika (SC/AoE), jer se kosi sa indirektnom kontrolom i
jednostavnošću. Tvrdi cap od 0% XP-a kao u WC3 bi kod nas ugasio rast heroja na kampanji, jer
nemamo PvP.

---

## 9. Izvori

- Majesty (porez, tax collector, kupovina heroja): https://www.wikipedia.org/wiki/Majesty:_The_Northern_Expansion,
  https://gamicus.fandom.com/wiki/Majesty:_The_Fantasy_Kingdom_Sim
- Majesty Gold HD, vodič kroz zgrade (rastuća cena kopija, pijaca kao glavni prihod):
  https://gameplay.tips/guides/6588-majesty-gold-hd.html
- Majesty walkthrough (više pijaca Lv1 > jedna Lv3, krčma): https://the-spoiler.com/STRATEGY/Cyberlore/majecty.1.html
- Majesty 2 vodič (cene gilda, palata): https://www.alteredgamer.com/majesty-2/50461-majesty-2-strategy-guide
- Warcraft III upkeep: https://classic.battle.net/war3/basics/upkeep.shtml
- Warcraft III heroji, XP i kripovi: https://classic.battle.net/war3/basics/heroes.shtml
- StarCraft supply: https://liquipedia.net/starcraft/Supply, https://liquipedia.net/starcraft/Supply_Depot
- Age of Empires II napredovanje kroz doba: https://www.ageofempires.com/learn-to-play/advancing-aoe2/,
  https://liquipedia.net/ageofempires/Castle_Age

Napomena: brojke klasika su sažete iz izvora i navedene su samo kao principi. Ništa nije
prepisano.
