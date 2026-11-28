# Predlog: revizija i proširenje gameplay dizajna

Status: PREDLOG za odobravanje (2026-11-28). Ništa iz ovog fajla nije urađeno u kodu.
Polazište je ono što igra već ima (`scripts/config.gd`, `kingdom.gd`, `hero.gd`, `monster.gd`,
`building.gd`, `scripts/maps/*.gd`) i odluke iz `docs/PLAN.md`. Svaka stavka ima oblik
**sada -> predlog -> zašto -> kako u kodu**, tako da se može odobriti ili odbiti zasebno.
Imena iz drugih igara služe samo kao referenca. U naš dizajn ne prenosimo nijedno ime ni sadržaj.

**Napomena o radu u toku:** dok je ovaj predlog pisan, radna kopija (nekomitovano) već je dobila
`guild_ranger` + Ranger, `guard_tower`, `marketplace` + `POTIONS`, `Config.LAIRS` (lair, cave, graveyard)
sa `lair_level` 1-3 (`LAIR_LEVEL`), kao i neprijatelje `bandit`, `cave_troll`, `skeleton` i `wraith`
(placeholder art). Predlog se na te vrednosti oslanja i menja samo ono što je potrebno. Stavke koje
su već u radu označene su sa **[u radu]**.

---

## 0. Sažetak na jednoj strani

**Šta zadržavamo (radi dobro):** indirektnu kontrolu (nagrade, zastavice za istraživanje),
heroje sa ličnošću (greed/retreat/rest_until), malo dragocenih heroja (jedna gilda po vrsti,
4 mesta, a 5 tek na nivou 4), dve odvojene progresije (nivo gilde daje sposobnosti celoj klasi,
nivo heroja daje lične osobine na 3/5/7/9), vremena regrutovanja i nadogradnje, jazbine skrivene u
magli, talase napada po mapi, otključavanje po mapama i autoplay balans.

**Glavni problemi koje vidim u postojećem stanju:**
1. Svi neprijatelji su zapravo vukovi (`FALLBACK_ENEMY`). Mape 3 i 4 obećavaju pauke, goblime i
   trolove, a koncepti nude potpuno druge porodice (šuma, groblje, pećina, močvara, bosovi).
2. Nema stata za odbranu. Smanjenja štete se množe (`shield_wall` 0.75 × `tough` 0.85), a izbegavanje
   se sabira bez granice (expertise 0.10 + `elusive` 0.15 + `slippery` 0.50 = 75% protiv napadača).
3. Jazbine nemaju nivoe, iako koncepti groblja i pećine imaju 3 vizuelna stadijuma. Rast je globalan
   (`Game.den_growth`).
4. Zamak nema ulogu u tehnološkom stablu (gejt je samo `requires_castle: 3` na nivou 4 gilde i
   druga gilda). Nedostaje „kostur“ napretka kao što je palata u žanru.
5. Kampanja ima 4 mape, a „nova stvar“ je na mapama 3 i 4 samo nivo nadogradnje. Nedostaje jedna
   jasna nova ideja po mapi.

**Top 6 preporuka (redom):**
1. **Neprijatelji vođeni podacima.** Osobine (`charge`, `regen`, `building_damage`, `steal_gold`,
   `ranged`, `resist`) idu u `Config.ENEMIES`, a talasi napada dobijaju sastav. Prvi novi neprijatelji
   su Dire Wolf i Wild Boar, jer art već postoji u konceptu šume.
2. **Jedan model odbrane:** `armor` (redukcija = armor / (armor + 50)) i jedna `evasion` sa gornjom
   granicom 35%. Shield Wall, Tough i oprema daju armor, ne posebne množioce.
3. **Jazbine sa 3 nivoa** (Lv1/2/3 = HP, broj čudovišta, raspon nivoa i sastav), sa slikom po nivou.
   Ovo zamenjuje globalni `den_growth`.
4. **Nivo zamka otključava zgrade, a mapa ograničava nivo zamka.** Otključavanje ima dva sloja:
   kampanja određuje **koje zgrade kraljevstvo poznaje** (kao jedinice koje se osvajaju kroz misije u
   SC2), a **nivo zamka određuje kada u partiji** mogu da se grade (kao palata u žanru, odnosno doba u
   AoE). Zamak ima 4 nivoa: Lv2 otvara red II i nivoe zgrada 2, Lv3 red III, nivoe 3 i drugu gildu
   (korisnikova odluka ostaje), a Lv4 gilde Lv4 (+1 mesto). Svaka mapa ima `max_castle_level`.
   Zaključane zgrade se vide sivo, sa „Requires Castle Lv2“. Detalji u odeljcima 1, 2 i 8.
5. **Kampanja od 8 mapa za prvo izdanje**, sa jednom novom ponudom za igrača i jednom novom pretnjom
   po mapi (vidi tabelu u odeljku 1). Postojeće 4 mape ostaju kao čin I, uz manje dorade.
6. **Pregled heroja (roster) i hronika palih.** Kad je heroja malo i dragoceni su, igrač mora da ih
   vidi na jednom mestu i da pamti one koje je izgubio.

**Prvo izdanje:** 8 mapa, 5 klasa heroja (Warrior, Rogue, Ranger, Priestess, Mage), 10 zgrada,
4 porodice neprijatelja (šuma, pećina i bandit, groblje, krilati) i 2 bosa (Wolf King, Bandit Lord).
Močvara, Knight, Berserker, Monk, Outrider i troglavi zmaj ostaju za čin III, odnosno proširenje.

---

## 1. Progresija kampanje

### Sada
| # | Mapa | Zgrade (`buildings`) | Max nivo | Neprijatelji (stvarno) | Početno zlato | Raid prvi/interval |
|---|------|------|---|---|---|---|
| 1 | Green Valley | guild_warrior | 1 | wolf (goblin -> fallback) | 350 | 300 / 150 |
| 2 | Howling Hills | + tavern | 1 | wolf | 480 | 190 / 95 |
| 3 | Spider Woods | + blacksmith | 2 | wolf (spider/goblin -> fallback) | 520 | 180 / 95 |
| 4 | Troll Bridge | isto | 4 | wolf (troll/goblin -> fallback) | 700 | 210 / 100 |

Primedbe: opis Spider Woods traži da se izgradi krčma, a ona je otključana još na mapi 2.
Troll Bridge ne uvodi novu zgradu ni neprijatelja. U poruci o napadu („A pack of %d wolves“,
`kingdom.gd::_update_raids`) vrsta je ukucana fiksno.

### Predlog: pravilo „jedna ponuda + jedna pretnja“
Svaka mapa uvodi tačno **jednu novu stvar za igrača** (zgradu, heroja ili mehaniku) i **jednu novu
pretnju** (vrstu neprijatelja ili osobinu). Mapa je tako napravljena da ta nova stvar bude rešenje
za tu pretnju. Na taj način je rađena kampanja StarCraft II: svaka misija daje novu jedinicu i ima
scenario koji pokazuje njenu snagu. Kingdom Rush uvodi neprijatelje po oblastima i retko, a ponavlja
ih da bi ih igrač naučio. Zato nova pretnja ne zamenjuje stare, nego im se dodaje.

Imena novih mapa uzeta su sa mape sveta iz korisnikovog lista (`golden-banner-sheet.png`: Wolfvale,
Whitburg, Riverford, Stonebridge, King's Rest, Blackwood). Ta imena su već naša.

| # | Mapa | Nova ponuda | Nova pretnja | Uči igrača | Max zamak | Lair-ovi |
|---|------|------|------|------|---|---|
| 1 | Green Valley (isto) | Warriors' Guild, Warrior, zastavice, nagrade | Wolf | osnovna petlja | 1 | Wolf Den Lv1 ×2 |
| 2 | Howling Hills (isto) | Tavern + Rogue | **Dire Wolf** (alfa koji vodi napad) | odmor košta, krčma vraća porez, talasi | 1 | Wolf Den Lv1-2 ×3 |
| 3 | **Blackwood** (preimenovan Spider Woods) | **nadogradnja zamka** -> Blacksmith + nivoi 2 | **Wild Boar** (juriš, oklop) | zamak otključava, oprema i oklop | 2 | Wolf Den, Boar Thicket |
| 4 | Troll Bridge (isto) | **Guard Tower** | **Cave Troll** (ruši zgrade, regeneracija) | odbrana grada, prioritet nagrade na trolu | 2 | Cave Lv1-2, Wolf Den |
| 5 | **Riverford** | **Marketplace** (napici, prihod) + zamak Lv3 (druga gilda) | **Bandit / Outlaw** (krade zlato od heroja, strelci) | ekonomija i čuvanje zlata heroja | 3 | Bandit Camp (Cave varijanta), Wolf Den |
| 6 | **Wolfvale** | **Rangers' Guild + Ranger** | **Forest Spirit** (skriven) + boss **Wolf King** | istraživanje, domet, prvi boss | 3 | Wolf Den Lv3, Spirit Grove, Wolf King's Lair |
| 7 | **King's Rest** | **Temple + Priestess** (lečenje, blagoslov) | groblje: **Skeleton, Ghoul, Wraith** + noć | tipovi štete (fizička/magija), lečenje | 3 | Graveyard Lv1-3 ×2-3 |
| 8 | **Stonebridge** | **Wizard Tower + Mage**, zamak Lv4 (gilde Lv4) | **Wyvern** (leti, napada zgrade) + boss **Bandit Lord** | AoE protiv rojeva, finale | 4 | Cave Lv3, Bandit Camp Lv3, Bandit Lord's Hold |
| - | Skirmish | sve | sve | - | 4 | nasumično |

### Predlog: dva sloja otključavanja (kampanja „šta“, zamak „kada“)
**Sada:** mapa direktno daje listu zgrada (`info()["buildings"]`, `Game.unlocked_buildings()`) i
maksimalni nivo svih zgrada (`max_building_level`). Nivo zamka utiče samo na drugu gildu i gilde Lv4.

**Ocena ideje „nivo zamka otključava zgrade“ (traženo od korisnika):**
- **Za:** to je poznat obrazac (palata u žanru, town hall u RTS-u, doba u AoE). Daje zamku pravu
  odluku: zlato i 90-180 s nadogradnje protiv regruta odmah. Pravi ritam „doba“ unutar jedne mape i
  radi u skirmish-u, gde je sada sve otključano od prve sekunde, pa nema napretka.
- **Protiv, ako se koristi sam:** na mapi 1 bi se odmah pojavili Tavern i Guard Tower (red I), a
  pravilo „jedna nova stvar po mapi“ bi se izgubilo. Nove mape ne bi imale šta da uvedu.
- **Preporuka: oba sloja.** Kampanja i dalje dodaje zgrade u **poznate** (kumulativno, kao do sada
  `buildings`), a zamak ih **otključava u partiji** po redu. Mapa dobija `max_castle_level` umesto
  `max_building_level`. Maksimalni nivo zgrade sledi iz nivoa zamka (pravilo u odeljku 2).
  `max_building_level` ostaje samo kao opcioni dodatni limit za posebne mape.

| # | Mapa | Poznate zgrade (kumulativno) | `max_castle_level` | Najviši nivo zgrada | Druga gilda | Početno zlato |
|---|---|---|---|---|---|---|
| 1 | Green Valley | Warriors' Guild | 1 | 1 | ne | 350 |
| 2 | Howling Hills | + Tavern | 1 | 1 | ne | 480 |
| 3 | Blackwood | + Blacksmith | 2 | 2 | ne | 520 |
| 4 | Troll Bridge | + Guard Tower | 2 | 2 | ne | 600 |
| 5 | Riverford | + Marketplace | 3 | 3 | da | 650 |
| 6 | Wolfvale | + Rangers' Guild | 3 | 3 | da | 700 |
| 7 | King's Rest | + Temple | 3 | 3 | da | 750 |
| 8 | Stonebridge | + Wizard Tower | 4 | 3 (gilde 4) | da | 800 |
| - | Skirmish | sve | 4 | 3 (gilde 4) | da | 500 |

Troll Bridge sada ima `max_building_level` 4 i 700 zlata. Predlog je da ostane na nivou 2 i 600
zlata, jer kula i trol nose mapu, a nivoi 3 dolaze sa mapom 5. Nova prva odluka na mapi 3 je
„nadogradi zamak da bi dobio kovačnicu“, a intro kartica (`new`) to i kaže: „Upgrade the Castle to
unlock new buildings“.

Čin III / proširenje (posle prvog izdanja): močvara (Drowner, Bog Hag, Giant Leech/Toad, mapa
„Whitburg Marsh“ ili nova), Knight, Berserker, Monk, Outrider i finale sa troglavim zmajem.

**Zašto 8:** četiri postojeće mape su tutorial koji već radi (čin I). Četiri nove mape troše
upravo one sisteme koji su već u izradi (Guard Tower, Marketplace, Rangers' Guild, lair-ovi groblja
i pećine) i daju svakom bosu iz koncepta po scenu. Osam mapa po 15-25 minuta daje 3-4 sata igre,
što je dovoljno za prvo izdanje.

**Cilj autoplay pobeda (proširenje postojećeg cilja 95/80/70/50-60):** 95 / 85 / 80 / 70 / 65 / 60 / 55 / 50%.
Bot (`main.gd::_autoplay_tick`) mora da nauči svaku novu zgradu pre nego što se mapa balansira.

**Kako u kodu:**
- `scripts/maps/<id>.gd::info()` već ima `buildings`, `max_building_level`, `new`, `raids`, `starting_gold`
  i `grace_period`. `buildings` postaje lista poznatih zgrada, `max_building_level` se zamenjuje sa
  `max_castle_level` (`kingdom.gd::max_building_level()` se računa iz zamka). Dodati: `"raids": {"pack": ["wolf","wolf","dire_wolf"], ...}`, `"boss": "wolf_king"`,
  `"objective_kind": "lairs" | "boss" | "survive"`, `"night": {...}` (mapa 7+).
- Spider Woods -> `blackwood.gd` (ili samo promeniti `name`/opis, uz zadržan id zbog progresa u `user://progress.cfg`).
- Nove mape: `riverford.gd`, `wolfvale.gd`, `kings_rest.gd`, `stonebridge.gd` + upis u listu kampanje (`game.gd`).
- Ispraviti opis Spider Woods/Blackwood (krčma je otključana ranije).

---

## 2. Zgrade i tehnološko stablo

### Sada
- Zgrade: castle (3 nivoa, prihod 3/5/8 g/s), guild_warrior i tavern (4 nivoa, kapacitet 4/4/4/5,
  sposobnosti na Lv2/Lv3), blacksmith (3 nivoa, gear_tier 1-3).
- Cene: guild 200, tavern 180, blacksmith 250. Gradnja traje 8-9 s, nadogradnja 60/120/180 s.
- Gejtovi: `max_building_level` po mapi, `requires_castle: 3` za gilde Lv4 i
  `SECOND_GUILD_CASTLE_LEVEL = 3` (cena ×2).

### Predlog A: zamak je kičma (kao palata u žanru)
U žanru palata otvara redove zgrada: hramovi i magija dolaze tek sa višim nivoom palate, a jače
zgrade imaju preduslove. U Age of Empires napredak u „doba“ traži zgrade iz prethodnog doba.
Kod nas važi isto, ali jednostavnije:

- **Pravilo 1 (zgrade):** nivo zamka otključava red zgrada (tabela ispod). Zgrada višeg reda se
  vidi u traci za gradnju, ali je siva i zaključana.
- **Pravilo 2 (nivoi):** nivo bilo koje zgrade ≤ nivo zamka. Gilde Lv4 (+1 mesto) traže zamak Lv4.
  Tako se nadogradnja zamka oseća kao „novo doba“.
- **Pravilo 3 (uslov za zamak):** Lv2 traži 2 dovršene zgrade, Lv3 traži 4 zgrade od kojih je
  jedna Lv2, a Lv4 traži 6 zgrada od kojih su dve Lv3 (ideja „dve zgrade iz doba“ iz AoE). Tako se
  zamak ne može „preskočiti“ bez grada.
- **Pravilo 4:** najviše jedan preduslov u vidu druge zgrade, da stablo ostane plitko.

**Nivoi zamka (tabela redova):**
| Zamak | Cena / vreme | HP / prihod | Uslov | Otključava zgrade | Najviši nivo zgrada | Ostalo |
|---|---|---|---|---|---|---|
| Lv1 Keep | - | 1500 / 3 g/s | - | Warriors' Guild, Tavern, Guard Tower | 1 | 1 gilda po vrsti, do 2 kule |
| Lv2 Castle | 300g / 90 s (sada isto) | 2000 / 5 g/s | 2 zgrade | Blacksmith, Marketplace, Rangers' Guild | 2 | do 3 kule |
| Lv3 Stronghold | 600g / 180 s (sada isto) | 2600 / 8 g/s | 4 zgrade, 1 na Lv2 | Temple, Wizard Tower | 3 | **druga gilda iste vrste** (×2 cena, kao sada), do 4 kule |
| Lv4 Citadel (novo) | 1000g / 240 s | 3200 / 11 g/s | 6 zgrada, 2 na Lv3 | kasnije klase (Knights' Hall, Monastery...) | 3, gilde 4 | gilde Lv4: +1 mesto |

| Red | Zgrada | Zamak | Dodatni uslov | Cena | Gradnja | Uloga |
|---|---|---|---|---|---|---|
| I | Warriors' Guild | 1 | - | 200 | 20 s | Warrior |
| I | Tavern | 1 | - | 180 | 20 s | Rogue, odmor uz porez |
| I | Guard Tower **[u radu]** | 1 | - | 150 (+40 za svaku sledeću) | 15 s | odbrana grada |
| II | Blacksmith | 2 | - | 250 | 25 s | oprema |
| II | Marketplace **[u radu]** | 2 | Tavern | 200 | 25 s | prihod, napici |
| II | Rangers' Guild **[u radu]** | 2 | - | 250 | 20 s | Ranger |
| III | Temple | 3 | Marketplace | 300 | 30 s | Priestess, oživljavanje |
| III | Wizard Tower | 3 | Blacksmith Lv2 | 320 | 30 s | Mage |
| IV | Knights' Hall, Monastery, Berserker Totem | 4 | jedna zgrada | 260-350 | 30 s | ostale klase |

**Interakcija sa „druga gilda na zamku Lv3“:** ostaje tačno kako je korisnik odlučio
(`SECOND_GUILD_CASTLE_LEVEL = 3`, `SECOND_GUILD_COST_MULT = 2.0`). Promena je samo u tome što gilde
Lv4 sada traže zamak Lv4 umesto Lv3 (`requires_castle: 4` na nivou 4 gilde). Razlog: zamak Lv3
inače odjednom daje i drugu gildu, i +1 mesto u svakoj gildi, i red III. To je prevelik skok broja
heroja, a kapacitet „ne sme brzo da raste“. Sa Lv4 se skok deli na dva koraka. Ako se korisniku
Lv4 ne dopada, alternativa je zamak sa 3 nivoa uz gilde Lv4 na zamku Lv3 (kao sada).

**Vizuelno:** zamak ima jedan koncept. Lv1-Lv3 su varijacije (više kula, zastave, svetla), a Lv4
je Lv3 sa zastavama i bakljama (overlay), isto kao gilde Lv4.

**UI zaključanih zgrada:**
- **Traka za gradnju** (`hud.gd`, petlja preko `Game.unlocked_buildings()`): poznate, a zaključane
  zgrade su prikazane sivo, sa katancem i tooltip-om „Requires Castle Lv2“ ili „Requires Tavern“.
  Klik ispisuje istu poruku (toast), kao sadašnji `placement_error`. Zgrade koje kampanja još nije
  uvela se ne prikazuju, da bi „NEW BUILDING“ kartica i dalje iznenadila.
- **Panel zamka** (`selection_panel.gd`, `Config.describe_upgrade`): opis nadogradnje dobija red
  „Unlocks: Blacksmith, Marketplace, Rangers' Guild · buildings up to Lv2“, a ako uslov nije ispunjen,
  dugme kaže „Needs 2 buildings“ (isti mehanizam kao postojeći „Needs Castle Lv%d“ u `action_blocked`).
  Na mapi sa limitom dugme kaže „Locked on this map“.
- **Panel zgrade:** dugme nadogradnje već prikazuje „Needs Castle Lv%d“. Isto važi za sve zgrade
  (pravilo 2), ne samo za nivo 4.
- **Poruka kad se zamak nadogradi:** „The Castle is now level 2! New buildings: Blacksmith, ...“
  (`kingdom.gd::on_upgraded`).

**Vreme gradnje:** sadašnjih 8-9 s je kratko u odnosu na nadogradnje od 60-180 s i na odluku
„regrutovanje traje“. Predlog je 15-30 s, da odluka o gradnji ima težinu, ali da ne kazni igrača
na početku (zgrada već počinje sa 10% HP, `CONSTRUCTION_START_HEALTH`).

### Predlog B: nivoi zgrada (3 vizuelna nivoa)
Svi koncepti imaju 3 stadijuma (Watchtower/Stone Tower/Fortified Tower, Trade Post/Marketplace/Trade
Hall, Ranger Hut/Lodge/Hall, a isto i lair-ovi). **Lv1/Lv2/Lv3 = tri slike.** Lv4 gilde koristi sliku
Lv3 sa dodatkom (zastava ili baklja, overlay u `entity_overlay.gd` ili zaseban sloj sprajta), jer daje
samo +1 mesto.

| Zgrada | Lv1 | Lv2 | Lv3 | Lv4 |
|---|---|---|---|---|
| Castle (sada) | 1500 HP, 3 g/s | 300g/90s: 2000 HP, 5 g/s | 600g/180s: 2600 HP, 8 g/s, gejt za red III | - |
| Warriors' Guild (sada) | 4 mesta | Shield Wall -> **+15 armor** | Cleave | +1 mesto (sada zamak Lv3, predlog zamak Lv4) |
| Tavern (sada) | heal 30, porez 60% | Backstab, 45/75% | Vanish, 60/90% | +1 mesto |
| Blacksmith (sada) | oprema T1 | T2 | T3 | - |
| Guard Tower | 300 HP, 8 dmg, domet 175 px, 1.4 s | 140g/60s: 450 HP, 13 dmg, 190 px | 280g/120s: 650 HP, 20 dmg, 210 px, traži Blacksmith Lv2 | - |
| Marketplace | +2 g/s, napitak 40 HP | 200g/60s: +3 g/s, 60 HP | 350g/120s: +4 g/s, 80 HP, „Ward Charm“ (+10 armor, kupuje heroj) | - |
| Rangers' Guild | 4 mesta | Eagle Eye: +25% domet i vidokrug | Volley: svaki 4. hitac pogađa 3 mete | +1 mesto |
| Temple | 4 mesta | Rite of Return (oživljavanje) | Blessing: oružja heroja nanose i magijsku štetu | +1 mesto |
| Wizard Tower | 4 mesta | Fireball (AoE) | Frost Nova (usporavanje) | +1 mesto |

Vrednosti za Guard Tower i Marketplace su iz Roblox prototipa (`majesty_blox/src/shared/Config.luau`,
GuardTower i Marketplace), preračunate na 5 px po studu. Rangers' Guild, Temple i Wizard Tower prate
obrazac postojećih gilda (cena +10-20%).

**Guard Tower ne sme da zameni heroje.** Predlog: najviše 2/3/4 kule (po nivou zamka), kule ne
mogu van `build_radius` i ne dobijaju nagrade ni XP. Ubistvo kulom daje kraljevstvu samo
`KILL_REWARD_KINGDOM`. Kula kupuje vreme da heroji stignu, ali ne rešava mapu.

**Kako u kodu:** `config.gd::BUILDINGS` (novi ključ po zgradi `"castle_level": 2` i
`"requires": "tavern"`, četvrti nivo zamka sa `"requires_buildings": [6, 2]`, gilde Lv4
`requires_castle: 4`), `kingdom.gd::placement_error` / `build_blocked` / `action_blocked` /
`max_building_level` (pravila 1-4, limit kula, `max_castle_level` sa mape),
`main.gd` (bot nadograđuje zamak kad mu treba zaključana zgrada),
`Config.BUILD_ORDER`, `building.gd` (kula: ciljanje i projektil, jer ista logika treba i Ranger-u),
`assets/buildings/<kind>_lv{1,2,3}.png` + `<kind>_meta.json`, `tools/art/export_buildings.py`.

---

## 3. Heroji

### Sada
| Klasa | Cena / obuka | HP | Šteta / cd | Domet | Brzina | Pohlepa | Povlačenje |
|---|---|---|---|---|---|---|---|
| Warrior | 110 / 15 s | 130 (+11/lvl) | 14 / 1.0 | 8 | 60 | 0.8-1.3 | 0.2-0.35 |
| Rogue | 125 / 12 s | 85 (+7/lvl) | 18 / 0.8 | 6 | 75 | 1.7-2.5 | 0.45-0.6 (beži od 2+) |

Nivoi 1-10 (`XP_TO_LEVEL` 40...1800), osobine na 3/5/7/9 (`HERO_FEATURES`), stat-boost na 4 i 8,
expertise na 5 i 9, ponos veterana od nivoa 4. Smrt je trajna i nema nikakvog traga.

### Predlog A: uloge klasa iz koncepata (prvo izdanje = prvih 5)
Ličnost je ključni deo igre sa indirektnom kontrolom. Zato svaka klasa dobija **jedno pravilo
ponašanja** koje igrač može da nauči i iskoristi, a ne samo drugačije brojeve. Tekst ličnosti
preuzimam sa korisnikovih listova.

| Klasa | Uloga | Pravilo ponašanja (AI) | Dopunjuje |
|---|---|---|---|
| Warrior (postoji) | tenk, branilac | hrabar, brani zgrade (`DEFEND_RANGE`) | drži neprijatelje dok drugi nanose štetu |
| Rogue (postoji) | skirmisher, lovac na blago | jako pohlepan, beži od 2+ (`ROGUE_CROWD`), pije | Sneak Attack dobija bonus kad Warrior drži metu |
| Ranger | ranged, izviđač | oprezan: bira mete slabije od sebe, `explore` 2.0, drži razmak (kiting) | otkriva lair-ove, ubija trolove i spore mete |
| Priestess | lečenje, podrška | **ne traži nagrade**: prati najranjenijeg heroja u grupi, leči ga i deli njegovu nagradu | čini Warrior-a besmrtnim, a Rogue-a hrabrijim |
| Mage | AoE, staklo | pohlepan za retkim nagradama: ignoriše nagrade < 100g, ali ga velike privlače sa cele mape | rojevi (Ghoul, vukovi), Wraith (magija) |
| Knight (kasnije) | konjica, juriš | ponos: ponos veterana od nivoa 1 (min. 50g) | brzo stiže do napada na grad |
| Berserker (kasnije) | velika šteta, rizik | nikad se ne povlači (`retreat` 0), +šteta kad je ranjen | finale, bosovi |
| Monk (kasnije) | jeftina pešadija | ne uzima zlato: brani grad, ne ide na nagrade | odbrana bez troška |
| Outrider (kasnije) | izviđanje | najbrži, prvi beži, `explore` 3.0 | preklapa se sa Ranger-om, pa je predlog da bude Ranger Lv4 varijanta ili da ga izbacimo |

### Predlog B: brojevi (novi model stata iz odeljka 5)
| Klasa | Cena / obuka | HP (+/lvl) | Šteta / cd | Tip | Domet px | Brzina | Armor | Pohlepa | Povlačenje |
|---|---|---|---|---|---|---|---|---|---|
| Warrior | 110 / 15 s | 130 (+11) | 14 / 1.0 | fiz | 8 | 60 | 10 | 0.8-1.3 | 0.2-0.35 |
| Rogue | 125 / 12 s | 85 (+7) | 18 / 0.8 | fiz | 6 | 75 | 3 | 1.7-2.5 | 0.45-0.6 |
| Ranger **[u radu]** | 145 / 14 s | 90 (+8) | 11 / 1.3 | fiz | 90 (+30 Eagle Eye) | 70 | 5 | 0.8-1.2 | 0.35-0.5 |
| Priestess | 150 / 20 s | 80 (+7) | 6 / 1.5 + heal 15/2 s | magija | 90 | 58 | 3 | 0 (ne traži) | 0.4-0.5 |
| Mage | 170 / 22 s | 70 (+6) | 16 AoE r40 / 1.8 | magija | 110 | 55 | 0 | 1.3-2.0 | 0.4-0.55 |

Domet od 100 px je ~5× melee radijus na 1x zumu, pa se Ranger vidi kako stoji iza Warrior-a.

**Kapacitet:** ostaje 4 (Lv4 = 5), jedna gilda po vrsti i druga na zamku Lv3 (korisnikova odluka).
Kraljevstvo u kasnoj igri: 5 klasa × 4-5 = 20-25 heroja najviše, a realno 10-14. Na otvorenoj tački
iz PLAN.md (3/5/7 po nivou) predlažem da **ostane 4/4/4/5**, jer odgovara cilju „malo i dragoceno“.

### Predlog C: krivulja nivoa
`XP_TO_LEVEL` (aditivni tempo, +40 po nivou) je dobar i ostaje. Dve izmene:
1. **XP za lair po nivou lair-a:** `XP_DEN` 150 -> `100 × den_level` (Lv1 100, Lv3 300). Uništenje
   lair-a Lv3 je tako veliki skok.
2. **Osobine za nove klase** (isti ritam 3/5/7/9, isti oblik `HERO_FEATURES`):

| Klasa | 3 | 5 | 7 | 9 |
|---|---|---|---|---|
| Ranger **[u radu, ostaje]** | Steady Aim (+20 domet) | Double Shot (×1.65 brzina) | Camouflage (15% dodge protiv melee) | Deadeye (20% dupla šteta = krit) |
| Priestess | Mend (leči i sebe) | Prayer of Healing (leči sve u r80) | Sanctuary (meta lečenja dobija +10 armor 5 s) | Martyr (jednom po borbi sprečava smrt saveznika) |
| Mage | Spark (+1 meta) | Arcane Reach (+20 domet) | Mana Shield (prvih 20 štete po borbi) | Meteor (svaki 5. napad 3× AoE) |

Postojeće: `slippery` (+0.5 dodge protiv napadača) je prejak kad se sabere. Predlog je da daje
+0.25, uz gornju granicu iz odeljka 5. `unbreakable` je opisan kao „shrug off a hit“, a u kodu je
dodge. Ostaje, ali ulazi u zajednički limit.

### Predlog D: oprema (kovačnica), napici (pijaca)
- **Sada:** `GEAR` weapon +3/+6/+10 dmg, armor +15/+35/+60 HP, za sve klase iste stvari (mačevi).
- **Predlog:** oružje ostaje „+šteta“, ali se ime prikazuje po klasi (Ranger: Hunting Bow ->
  Yew Longbow -> Runed Bow, Mage: Oak Staff...), a ključ i cena ostaju isti. Oklop daje **HP + armor**:
  Leather +10 HP/+5 armor, Chain +25/+10, Plate +40/+18 (Mage i Priestess nose do Chain).
  Runed (T3) oružje nanosi 25% magijske štete, što je prvi odgovor na Wraith-a pre hrama.
- **Napici (Marketplace):** heroj nosi do 2 napitka (15g, porez kraljevstvu `SHOP_TAX`) i pije jedan
  kad padne ispod `retreat_at`, pre nego što pobegne. To smanjuje šetnje kući na velikim mapama
  i daje herojima još jedan način da troše zlato (glavni žanrovski izvor prihoda).

### Predlog E: smrt i vrednost
U Darkest Dungeon-u je trajna smrt srž odnosa prema herojima, ali je tamo spisak heroja dubok (31).
Kod nas je spisak plitak (4 po gildi), pa je gubitak heroja nivoa 7 skoro nepopravljiv.
- **Ostaje:** smrt je trajna kao osnovno pravilo.
- **Novo 1 (jeftino):** **Hronika palih.** Ime, klasa, nivo, broj ubistava i gde je pao, prikazano na
  ekranu kraja mape i na mapi sveta. Na mestu smrti ostaje nadgrobni krst (prop, nema gameplay). Ovo
  ne košta balans, a daje emociju.
- **Novo 2:** pali heroj ispušta **kesu zlata** (njegovo nošeno zlato). To je meta sa nagradom koju
  drugi heroji pokupe, kao zastavica. Pohlepni Rogue rizikuje da bi je uzeo.
- **Novo 3 (hram Lv2, mapa 7+):** **Rite of Return**: u roku od 60 s posle smrti heroj se oživljava
  za `40 × nivo` zlata, uz obuku od 20 s u hramu, a gubi jedan nivo XP-a (nikad ispod praga trenutnog nivoa − 1).
- **Za odluku korisnika (nisko):** jedan „šampion“ (najviši preživeli heroj) prelazi na sledeću mapu.
  Ovo je u sukobu sa odlukom „nema početnih heroja“, pa ga samo pominjem.

---

## 4. Neprijatelji

### Sada
Samo `wolf` (28 HP, 5 dmg, 0.9 s, 70 px/s). Nivo čudovišta dodaje +30% HP, +25% štete i +50%
nagrade po nivou (`MONSTER_LEVEL`). Lair je jedan tip (`Config.DEN`) sa preklapanjem po mapi.
`DEN_GROWTH_INTERVAL`/`DEN_GROWTH_CAP` povećavaju nivo svih jazbina odjednom.

### Predlog A: porodice iz koncepata, sa ulogama
Svaka porodica ima 3 uloge: **roj** (brz, slab, u čoporu), **jezgro** i **specijalista**
(osobina koja traži odgovor). Osobine su podaci u `Config.ENEMIES`, a ne nove klase u kodu.

| Porodica (lair) | Neprijatelj | Uloga | HP | Šteta / cd | Brzina | Armor | Osobina | Nagrada | Mapa |
|---|---|---|---|---|---|---|---|---|---|
| Šuma (Wolf Den) | Wolf | roj | 28 | 5 / 0.9 | 70 | 0 | - | 8 | 1+ |
| | Dire Wolf | vođa | 90 | 10 / 1.0 | 72 | 5 | `pack_leader`: vukovi u r120 +20% štete | 25 | 2+ |
| | Wild Boar | tenk | 110 | 12 / 1.4 | 55 | 15 | `charge` ×1.8 na metu > 80 px, prvi udarac ×2 | 22 | 3+ |
| | Forest Spirit | caster | 70 | 9 / 1.6 | 50 | 0 | `ranged` 100, `stealth`: vidljiv samo na < 90 px | 28 | 6+ |
| Pećina (Cave) | Cave Troll | razbijač | 220 | 18 / 1.6 | 40 | 10 | `regen` 3/s, `building_damage` ×2 | 40 | 4+ |
| Bandit (Bandit Camp, varijanta Cave) | Bandit | jezgro | 55 | 7 / 1.1 | 58 | 8 | `steal_gold` 8 po udarcu (vraća se kad umre), `prefers_heroes` | 14 | 5+ |
| | Bandit Archer | ranged | 40 | 6 / 1.4 | 55 | 3 | `ranged` 120 | 14 | 5+ |
| Groblje (Graveyard) | Skeleton Warrior | jezgro | 60 | 8 / 1.2 | 40 | 20 | otporan na fizičku štetu kroz armor | 14 | 7+ |
| | Ghoul | roj | 45 | 7 / 0.8 | 75 | 0 | `lifesteal` 0.3 | 12 | 7+ |
| | Wraith | specijalista | 70 | 11 / 1.1 | 60 | 0 | `resist.physical` 0.75, `ignores_armor` | 22 | 7+ |
| Krilati | Wyvern | napadač | 160 | 15 / 1.2 | 85 | 5 | `flying` (preko prepreka i reke), `prefers_buildings` | 45 | 8 |
| Močvara (kasnije) | Drowner, Bog Hag, Giant Leech, Toad | roj / caster / lifesteal / pull | - | - | - | - | `curse`, `summons` | - | čin III |

Bandit, Cave Troll, Skeleton i Wraith su **[u radu]** sa vrednostima iz prototipa (Troll 160 HP /
14 dmg, Wraith kao ranged bacač „bolt“-a na 90 px sa `ignores_armor`). Te vrednosti mogu da ostanu.
Brojevi iz tabele su cilj tek posle uvođenja armor modela (odeljak 5), kad se troll pojačava jer
heroji dobijaju armor. Wraith kao ranged je dobra odluka iz radne kopije i ostaje, a predlog mu
dodaje samo `resist.physical` (vidi ispod).

Brojevi su postavljeni tako da je Lv1 jezgro ≈ 2 vuka, a specijalista ≈ 3 vuka po snazi (vidi
indeks snage u odeljku 5). Osobine i vrednosti su delom iz Roblox prototipa (Troll regen 3, Bandit
StealGold 8, Wraith IgnoresArmor). Prototip je naš, pa je ovo dozvoljeno preuzimanje.

**Wraith „imun na obično oružje“ (opis sa koncepta):** potpuna imunost je loša u igri gde igrač ne
bira ko napada, jer bi heroji beskonačno udarali u prazno. Predlog je 75% otpora na fizičku štetu.
Odgovor su magija (Mage, Priestess), Runed T3 oružje i Blessing hrama. Heroji bi trebalo da „znaju“
za ovo: heroj bez magije računa Wraith-a kao 3× opasnijeg u `_find_bounty`.

### Predlog B: lair-ovi sa 3 nivoa
Koncepti groblja (Burial Ground/Cemetery/Necropolis) i pećine (Cave Entrance/Cave Lair/Deep Cave)
imaju 3 stadijuma. Isto važi i za Wolf Den.

| Nivo lair-a | HP | `max_alive` | Interval | Nivo čudovišta | Sastav (primer: Cave) | XP |
|---|---|---|---|---|---|---|
| 1 | 400 | 3 | 16 s | 1 | troll ×0, bandit 100% | 100 |
| 2 | 700 | 4 | 14 s | 1-2 | bandit 70%, troll 30% | 200 |
| 3 | 1000 | 5 | 12 s | 2-3 | bandit 50%, archer 25%, troll 25% | 300 |

**[u radu]:** `Config.LAIRS` + `lair_level` (1-3) + `LAIR_LEVEL` = {hp +50%, +1 nivo čudovišta,
+1 max_alive po nivou} već pokrivaju HP, broj i nivo, uz sastav kao listu (`"enemies": ["bandit",
"bandit", "cave_troll"]`). Predlog dodaje samo dve stvari: **sastav po nivou** (troll tek od Lv2,
kao u tabeli) i **rast nivoa tokom mape** (ispod), plus sliku po nivou.

- **Rast:** svaki lair raste sam za sebe na `den_growth_interval` (vrednost po mapi ostaje), do
  `den_max_level` po mapi. Ovo zamenjuje globalni `Game.den_growth`, a nagrada za brzo delovanje ostaje.
  Lair pod napadom ne raste. Lair koji raste menja sliku i šalje poruku („The cave grows deeper...“).
- **Mapa određuje početni i maksimalni nivo** po lair-u u `place_dens` (sada se tu postavljaju
  `min_level`/`max_level` čudovišta).

### Predlog C: talasi napada
- **Sada:** veličina raste za `growth`, a nivo za `level_growth` po talasu. Uvek su to vukovi.
- **Predlog:** `raids.pack` je lista vrsta koja se ponavlja (`["wolf","wolf","dire_wolf"]`), a od
  mape 5 talas dolazi iz najbližeg lair-a porodice. **Gornja granica veličine talasa** (`size_cap`, npr. 10),
  jer bez nje na dugim mapama raste beskonačno. Iznad granice raste samo nivo. Poruka koristi `Config.plural`.
- Od mape 7 talasi dolaze noću (vidi odeljak 7).

### Predlog D: bosovi
Bos je jedinstveni lair („Hold“) sa čuvarem koji stoji u radijusu (`guard_radius`, kao Goblin King u
prototipu) i daje velik cilj za nagradu.

| Boss | Mapa | HP | Šteta / cd | Osobine | Nagrada |
|---|---|---|---|---|---|
| Wolf King | 6 Wolfvale | 900 | 22 / 1.3 | zavija na 66% i 33% HP: doziva 3 vuka; `pack_leader` | 400 |
| Bandit Lord | 8 Stonebridge | 1300 | 26 / 1.4 | ispod 50% okuplja strelce, `steal_gold` 20 | 600 |
| Three-Headed Dragon | čin III finale | 3000 | 3×18 / 1.8, vatra u konusu | 3 glave = 3 trake HP, `flying` posle prve glave | 1500 |

Pobeda na bos mapi: uništiti sve lair-ove **ili** ubiti bosa (bos lair se računa kao lair).

**Kako u kodu:** `config.gd::ENEMIES` (novi unosi + osobine), `monster.gd::setup/think/hit`
(osobine kao kratke grane: `charge`, `regen`, `ranged`, `steal_gold`, `flying` preko nav-a), `unit.gd`
(projektil za ranged), `building.gd` (nivo lair-a, `spawn_table`, slike po nivou),
`map_gen.gd::place_dens` (nivoi i tip lair-a), `kingdom.gd::_update_raids` (sastav, poruka, granica),
`Config.DEN` -> `Config.LAIRS` po tipu.

---

## 5. Model stata

### Sada (pregled)
- Napad: `damage` × (1 + expertise) + Sneak Attack, uz Backstab (25%, ×3) i Cleave (50% u r30).
- Odbrana: Shield Wall ×0.75, Tough ×0.85, dodge = expertise + elusive + slippery + unbreakable (bez granice).
- Rast heroja: +HP po nivou (hit die), +1 šteta, ×1.15 na 4 i 8, Extra Attack ×1.65 brzine na 5 (Warrior).
- Rast čudovišta: +30% HP i +25% štete po nivou.

Problemi: množioci se slažu nepredvidivo, oklop iz opreme je samo HP, nema načina da neprijatelj
bude „otporan“ ili da „probija oklop“, a dodge može da pređe 50%.

### Predlog: 7 stata, 3 formule
| Stat | Značenje | Ko ima |
|---|---|---|
| `max_hp` | zdravlje | svi |
| `damage` | šteta po udarcu | svi |
| `attack_cooldown` | sekunde između udaraca | svi |
| `attack_range` | domet (8 = melee, 90-120 = ranged) | svi |
| `speed` | px/s | svi |
| `armor` | odbrana od fizičke štete | svi (0 = bez) |
| `evasion` | šansa da se izbegne udarac, granica 35% | heroji, retki neprijatelji |
| (opciono) `crit` | šansa za ×2 štetu | heroji (Rogue, Ranger) |
| `damage_type` | `physical` ili `magic` | napadači |

**Formule:**
1. **Armor:** `taken = dmg × 50 / (50 + armor)` (samo za fizičku štetu). Armor 10 -> −17%, 25 -> −33%,
   50 -> −50%. Smanjenje opada sa svakim poenom, pa slaganje nikad ne daje imunost.
   - Shield Wall: +15 armor (umesto ×0.75), Tough as Iron: +10 armor (umesto ×0.85).
   - `ignores_armor` (Wraith) preskače formulu.
2. **Magija:** `taken = dmg × (1 − resist.magic)`. Armor ne važi za magiju. Neprijatelj sa
   `resist.physical` prima `dmg × (1 − resist.physical)` od fizičke štete, posle armora.
3. **Evasion:** zbir svih izvora, sa granicom `EVASION_CAP = 0.35`.
   - Expertise 5/10%, Elusive 15%, Slippery +25% protiv napadača, Unbreakable 20%.
4. **Krit (opciono):** `crit` šansa, množilac `CRIT_MULT = 2.0`. Backstab postaje „+20% krit
   za Rogue-a“ (sada je 25% × 3, što je 1.5× prosek, a predlog daje 1.2×, uz manje varijanse).
   Ovo je za odluku korisnika: Backstab sa ×3 je zabavan za gledanje, pa ga treba zadržati ako
   se igraču sviđa.

**Rast po nivou** (ostaje oblik, samo zapisan kao formula):
- Heroj: `HP = base + hp_per_level × (L−1)`, `dmg = base + 1 × (L−1)` + boost na 4 i 8 + expertise.
- Čudovište: `stat × (1 + k × (lvl−1))`, k = 0.30 za HP i 0.25 za štetu (kao sada), **+2 armor po nivou**.

### Alat za balans: indeks snage
`snaga = sqrt(efektivni_HP × DPS)`, gde je `efektivni_HP = HP × (50+armor)/50 / (1−evasion)`, a `DPS = damage / cooldown`.
Grupa od n jednakih jedinica ima snagu ~n × snaga (dovoljno za grubu procenu). Ovo autoplay može
da ispisuje uz rezultat, pa se na osnovu toga podešava sastav lair-a.

| Jedinica | HP | DPS | Armor | Snaga |
|---|---|---|---|---|
| Wolf Lv1 | 28 | 5.6 | 0 | 12.5 |
| Wolf Lv3 | 45 | 8.3 | 4 | 20 |
| Dire Wolf Lv1 | 90 | 10 | 5 | 31 |
| Cave Troll Lv1 | 220 | 11.3 | 10 | 54 |
| Warrior Lv1 (bez opreme) | 130 | 14 | 10 | 47 |
| Warrior Lv5 (T2 oprema, Extra Attack) | ~230 | ~40 | 20 | ~110 |
| Warrior Lv9 (T3, Shield Wall) | ~330 | ~55 | 43 | ~180 |

**Pravilo dizajna:** čudovište nivoa M odgovara heroju nivoa ≈ 2M − 1. Lair Lv3 (čudovišta 2-3)
traži heroje 4-5 nivoa ili grupu od 3-4 heroja nivoa 2-3. Iz toga sledi tabela tempa po mapi:

| Mapa | Nivo čudovišta | Lair nivoi | Očekivani najviši heroj na kraju |
|---|---|---|---|
| 1 | 1 | 1 | 3 |
| 2 | 1-2 | 1-2 | 4 |
| 3 | 1-2 | 1-2 | 5 |
| 4 | 1-3 | 1-2 | 5-6 |
| 5 | 2-3 | 2-3 | 6 |
| 6 | 2-3 + boss | 2-3 | 7 |
| 7 | 2-4 | 2-3 | 7-8 |
| 8 | 3-4 + boss | 3 | 8-9 |

Nivo 10 ostaje retka nagrada (skirmish, duge mape).

**Kako u kodu:** `entity.gd::take_damage` dobija `(amount, attacker, type)`, a armor i resist se
računaju na jednom mestu. `hero.gd::take_damage` se svodi na evasion, Second Wind i Vanish.
`config.gd` dobija `ARMOR_K = 50`, `EVASION_CAP = 0.35`, `CRIT_MULT`, a `ABILITIES.shield_wall`
dobija `"armor": 15`. `GEAR.armor` dobija `"armor"`. Posle izmene treba uraditi autoplay balans na
sve 4 postojeće mape (ciljevi iz PLAN.md).

---

## 6. Ekonomija

### Sada
- **Prihod:** zamak 3/5/8 g/s (oko 180-480 g/min), `KILL_REWARD_KINGDOM` 5g, porez krčme 60-90%
  od 3 g/s, porez kovačnice 50%, neiskorišćena nagrada se vraća. (`docs/DESIGN.md` još navodi
  „+10g na 4 s“ i regrutovanje za 60g, što je zastarelo.)
- **Troškovi:** zgrade 180-250, regruti 110-125, nadogradnje 220-700, nagrade 25-400, zastavice 50.

### Predlog
Žanrovska suština: **zlato kruži.** Kraljevstvo plaća herojima nagrade, a heroji ga troše u gradu
(oprema, krčma, napici, hram), pa se deo vraća kroz porez. Što više zgrada gde heroji troše, to
više prihoda iz istih nagrada. Pijaca u žanru je glavni rani izvor prihoda. Mi to dobijamo kroz
pasivni prihod pijace i porez na napitke.

| Izvor | Sada | Predlog |
|---|---|---|
| Zamak | 3/5/8 g/s | ostaje |
| Ubistvo | 5g kraljevstvu | ostaje. Bos: 50g kraljevstvu |
| Krčma | porez 60-90% | ostaje |
| Kovačnica | 50% | ostaje |
| Pijaca | - | +2/3/4 g/s + porez 50% na napitke |
| Hram | - | donacije: heroj na odmoru u hramu plaća 2 g/s (porez 80%), leči 25/s |
| Bandit | - | krade zlato od heroja. Ubistvo vraća ukradeno (gubitak ako niko ne ubije) |

| Trošak | Predlog |
|---|---|
| Druga gilda | ×2 (ostaje) |
| Guard Tower | 140 + 40 za svaku sledeću (kod nas i kule postaju skuplje, jer ne želimo da zamene heroje) |
| Rite of Return | 40 × nivo |
| Nagrada | koraci 25/50/100/200/400 ostaju. Dodati 800 od mape 6 (bosovi i ponos veterana nivoa 8+: min 125g) |

**Ciljevi tempa (meriti autoplay-om, dodati u `_result_stats`):**
| Mapa | Trajanje | Zlata ukupno | Heroja na kraju | Udeo prihoda iz poreza |
|---|---|---|---|---|
| 1 | 10-14 min | ~2.5k | 4-6 | 5-10% |
| 2 | 14-18 | ~4k | 6-8 | 15% |
| 3 | 15-20 | ~5k | 7-9 | 20% |
| 4 | 18-22 | ~6k | 8-10 | 20% |
| 5-8 | 20-28 | 7-10k | 10-14 | 25-30% |

„Udeo poreza“ je mera da li petlja „nagrada -> trošenje -> porez“ radi. Ako je ispod 10% posle
mape 3, zgrade za trošenje su preslabe ili heroji premalo zarađuju.

**Kako u kodu:** `config.gd` (Marketplace, Temple, cene kula), `kingdom.gd` (porez napitaka,
`building_cost` za kule, hram), `game.gd::stats` (`tax_income`, `bounties_paid`), `hero.gd`
(kupovina napitaka uz postojeći `_find_shopping`, kesa zlata kod smrti).

---

## 7. Šta igri još nedostaje (prioritet)

| Prioritet | Stavka | Zašto | Gde |
|---|---|---|---|
| P1 | **Roster heroja** (lista: ime, klasa, nivo, HP, stanje, zlato; klik = kamera i izbor) | malo i dragoceno znači da ih igrač prati, a bez minimape je ovo jedini pregled | `hud.gd`, `selection_panel.gd` |
| P1 | **Ekran kraja mape** sa statistikom i hronikom palih | nagrada za igru, pamćenje heroja | `hud.gd`, `game.gd::stats` |
| P1 | **Raznolikost ciljeva:** `lairs` (sada), `boss`, `survive` (preživeti N talasa ili X minuta) | svaka mapa sa istim ciljem postaje ista | `kingdom.gd::_process/finish`, `maps/*.gd` |
| P2 | **Sporedni cilj po mapi** (npr. „ne izgubi heroja“, „završi za 15 min“) -> zastavice na mapi sveta | ponovno igranje bez novog sadržaja | `game.gd::complete_map`, `world_map.gd` |
| P2 | **Dan/noć u gameplay-u** (API svetla postoji): noć traje ~25% ciklusa, čudovišta +1 nivo, talasi noću, oprezni heroji (retreat ≥ 0.4) idu kući | groblje (mapa 7) dobija smisao, plus ritam „pripremi se pa izdrži“ | `lighting.gd`, `kingdom.gd`, `hero.gd` |
| P2 | **Događaji:** lutajući bos, karavan trgovca (štiti ga za nagradu), pomračenje (nema prihoda 30 s) | iznenađenje usred mape | novi `events.gd` uz `kingdom.gd` |
| P3 | **Pregled nagrada** (lista aktivnih nagrada i koliko heroja ide na koju) | rešava otvoreni problem preklapanja zastavica nagrada | `hud.gd` |
| P3 | **Moral / strah** (heroj koji vidi pad saveznika ima retreat +0.1 na 30 s) | Darkest Dungeon pokazuje da stres pravi priču, ali kod nas samo kao blag modifikator | `hero.gd` |
| P3 | **Tax collector** NPC (iz koncepta) nosi porez sa pijace i krčme u zamak; može ga napasti | vizuelna ekonomija, cilj za napadače | kasnije, posle novog standarda jedinica |
| P3 | Mapa sveta sa izborom (već planirano u PLAN.md) | nelinearnost (u SC2 posle 3 fiksne misije igrač bira redosled) | `world_map.gd` |

Predlog za mapu sveta: mape 1-3 su fiksne, a posle toga se 4 i 5 mogu igrati bilo kojim redom,
isto kao i 6 i 7. Mapa 8 traži sve prethodne. Otključavanja zavise od pređenih mapa, a ne od
redosleda. Ovo odgovara ideji korisnika o nelinearnoj mapi sveta.

---

## 8. Plan po koracima (za odobravanje stavku po stavku)

Svaki korak je mali, igra posle njega radi i autoplay balans se ponovo proverava. Redosled poštuje
zavisnosti. Koraci označeni sa (A) traže art.

| # | Korak | Fajlovi / sistemi | Zavisi od |
|---|---|---|---|
| 1 | **Čišćenje:** poruka talasa sa `Config.plural`, sastav talasa `raids.pack`, granica veličine talasa, ispravka opisa Spider Woods, ažuriranje `DESIGN.md` (stara ekonomija) | `kingdom.gd`, `maps/*.gd`, `docs/DESIGN.md` | - |
| 2 | **Armor + evasion cap:** formula, Shield Wall/Tough/oprema prelaze na armor, Slippery 0.25 | `entity.gd`, `hero.gd`, `monster.gd`, `config.gd` | - |
| 3 | **Osobine neprijatelja vođene podacima** (`charge`, `regen`, `building_damage`, `steal_gold`, `pack_leader`) + Dire Wolf i Wild Boar (A: koncept šume) | `monster.gd`, `config.gd`, `assets/units/` | 2 |
| 4 | **Lair nivoi 1-3** (po lair-u, slike po nivou, XP po nivou), umesto globalnog `den_growth` | `building.gd`, `kingdom.gd`, `map_gen.gd`, `config.gd` (A: 3 slike Wolf Den) | 3 |
| 5 | **Roster heroja + ekran kraja sa hronikom palih** + kesa zlata palog heroja | `hud.gd`, `selection_panel.gd`, `hero.gd`, `game.gd` | - |
| 6a | **Zamak otključava zgrade:** ključ `castle_level` po zgradi, mape `max_castle_level` umesto `max_building_level`, `buildings` = poznate zgrade (kumulativno), pravilo nivo zgrade ≤ nivo zamka | `config.gd`, `kingdom.gd` (`placement_error`, `build_blocked`, `action_blocked`, `max_building_level`), `maps/*.gd`, `game.gd::unlocked_buildings` | - |
| 6b | **UI zaključanih zgrada:** sive ikone sa katancem i „Requires Castle Lv2“ u traci za gradnju, „Unlocks: ...“ u opisu nadogradnje zamka, poruka kad se zamak nadogradi | `hud.gd`, `selection_panel.gd`, `Config.describe_upgrade`, `kingdom.gd::on_upgraded` | 6a |
| 6c | **Uslovi za zamak + zamak Lv4** (2/4/6 zgrada, gilde Lv4 na zamku Lv4), vremena gradnje 15-30 s, bot nadograđuje zamak kad mu treba zgrada | `config.gd`, `kingdom.gd`, `main.gd` | 6a |
| 7 | **Guard Tower [u radu]:** dodati limit po nivou zamka (2/3/4) i rastuću cenu (+40) (A: 3 nivoa iz koncepta) | `kingdom.gd::building_cost`, `config.gd` | 6a |
| 8 | **Cave lair + Cave Troll [u radu]:** dodati sastav po nivou lair-a, Troll Bridge dobija novu pretnju i kulu | `config.gd::LAIRS`, `maps/troll_bridge.gd` (A) | 4, 7 |
| 9 | **Marketplace + napici [u radu]:** dodati preduslov Tavern i red II | `config.gd` (A) | 6a |
| 10 | **Bandit Camp + Bandit/Archer + mapa Riverford** (Bandit [u radu]) | `monster.gd` (ranged, steal), `maps/riverford.gd` (A) | 3, 8, 9 |
| 11 | **Rangers' Guild + Ranger [u radu]:** uskladiti sa redom II (zamak Lv2) i mapom 6 | `config.gd`, `maps/*.gd` (A) | 6a |
| 12 | **Bos sistem + Wolf King + Forest Spirit + mapa Wolfvale**, cilj `boss` | `monster.gd`, `building.gd`, `kingdom.gd`, `maps/wolfvale.gd` (A) | 4, 11 |
| 13 | **Tipovi štete (magija/resist) + Graveyard lair (Skeleton, Ghoul, Wraith)** | `entity.gd`, `config.gd` (A) | 2, 4 |
| 14 | **Temple + Priestess** (prati i leči, Rite of Return) | `hero.gd` (novo ponašanje „prati grupu“), `config.gd` (A) | 13 |
| 15 | **Dan/noć u gameplay-u + mapa King's Rest** | `lighting.gd`, `kingdom.gd`, `hero.gd`, `maps/kings_rest.gd` | 13, 14 |
| 16 | **Wizard Tower + Mage (AoE) + Wyvern (`flying`) + Bandit Lord + mapa Stonebridge**, gilde Lv4 | `hero.gd`, `monster.gd`, `maps/stonebridge.gd` (A) | 10, 12, 13 |
| 17 | Mapa sveta sa nelinearnim redom, sporedni ciljevi | `world_map.gd`, `game.gd` | 10-16 |
| 18 | Čin III: močvara, Knight/Berserker/Monk, zmaj | - | prvo izdanje |

**Preporuka za prvi talas rada (odmah):** koraci 1, 2, 5 i 6a-6c. Ne traže art, popravljaju temelj
(stat model, tehnološko stablo, pregled heroja) i ne menjaju sadržaj mapa. Posle njih ide autoplay
balans 4 mape, pa korak 3 (prvi novi neprijatelji iz postojećeg koncepta šume).

**Odluke koje čekaju korisnika:**
1. Plan kampanje od 8 mapa i imena (Blackwood, Riverford, Wolfvale, King's Rest, Stonebridge).
2. Zamak otključava zgrade (dva sloja: kampanja „šta“, zamak „kada“), `max_castle_level` po mapi,
   pravilo „nivo zgrade ≤ nivo zamka“, redovi I/II/III/IV i zamak Lv4 (gilde Lv4 sa zamka Lv3 na Lv4).
3. Armor formula i granica izbegavanja od 35% (menja osećaj Warrior-a i Rogue-a).
4. Backstab: ostaje ×3 (zabavno) ili prelazi u krit ×2.
5. Wraith: 75% otpora umesto imuniteta.
6. Smrt: hronika, kesa zlata, Rite of Return (da/ne za svaku).
7. Outrider: izbaciti ili spojiti sa Ranger-om.
8. Kapacitet gilde ostaje 4/4/4/5 (zatvara otvorenu tačku 3/5/7 iz PLAN.md).

---

## Izvori (referenca, ništa nije preuzeto)
- StarCraft II kampanja (svaka misija dodaje jedinicu, otključavanja traju, 3 fiksne misije pa izbor):
  [Liquipedia: Campaign](https://liquipedia.net/starcraft2/Campaign),
  [Wikipedia: Wings of Liberty](https://en.wikipedia.org/wiki/StarCraft_II:_Wings_of_Liberty),
  [TV Tropes: Wings of Liberty](https://www.tvtropes.org/pmwiki/pmwiki.php/VideoGame/WingsOfLiberty)
- Warcraft III (XP po nivou, smanjen XP od slabih protivnika, upkeep):
  [Warcraft Wiki: Hero](https://warcraft.wiki.gg/wiki/Hero_unit),
  [Classic Battle.net: Upkeep](https://classic.battle.net/war3/basics/upkeep.shtml),
  [Hive Workshop: Upkeep](https://classic.hiveworkshop.com/war3/basics/upkeep.shtml)
- Age of Empires II (napredak u doba traži zgrade iz prethodnog doba):
  [ageofempires.com: Advancing](https://www.ageofempires.com/learn-to-play/advancing-aoe2/),
  [Liquipedia: Castle Age](https://liquipedia.net/ageofempires/Castle_Age)
- Majesty 1/2 (palata otvara hramove i magiju, preduslovi zgrada, pijaca kao prihod, oživljavanje, cena raste po zgradi):
  [Majesty Gold HD: All Buildings Guide](https://gameplay.tips/guides/6588-majesty-gold-hd.html),
  [Majesty walkthrough (strategygamers)](https://strategygamers.com/walkthrough/majecty-the-fantasy-kingdom-sim),
  [Majesty 2 Strategy Guide](https://www.alteredgamer.com/majesty-2/50461-majesty-2-strategy-guide),
  [Game Informer: Majesty 2 review](https://www.gameinformer.com/games/majesty_2_the_fantasy_kingdom_sim/b/pc/archive/2009/10/08/review.aspx)
- Darkest Dungeon (trajna smrt, stres, dubok spisak heroja):
  [Game Developer: deep bench](https://gamedeveloper.com/design/encouraging-the-player-to-have-a-deep-bench-darkest-dungeon),
  [Game Developer: Affliction system](https://gamedeveloper.com/design/game-design-deep-dive-i-darkest-dungeon-s-i-affliction-system),
  [Wikipedia: Darkest Dungeon](https://wikipedia.com/wiki/Darkest_Dungeon)
- Kingdom Rush (retko i postepeno uvođenje neprijatelja, oklopljeni neprijatelji kao tema, tempo talasa):
  [Game Developer: Kingdom Rush campaign level design](https://www.gamedeveloper.com/design/kingdom-rush---the-wonderful-campaign-level-design),
  [mechanicsofmagic: Kingdom Rush](https://mechanicsofmagic.com/?p=2124)
- Northgard (zima kao ritam pritiska, više uslova pobede):
  [Game Developer: multiple victory states](https://gamedeveloper.com/design/crafting-the-multiple-victory-states-of-the-rts-i-northgard-i-),
  [PC Gamer: Northgard](https://www.pcgamer.com/northgard-is-like-a-viking-themed-age-of-empires-with-dynamic-seasons/)
- Interno: `c:\Users\Nemanja\work\RobloxGames\majesty_blox\src\shared\Config.luau` (GuardTower, Marketplace,
  RangerLodge, TempleOfLight, WizardTower, neprijatelji Troll/Bandit/Wraith/Golem/GoblinKing), `concept/*.png`.
