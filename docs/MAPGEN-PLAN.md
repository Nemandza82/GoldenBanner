# Generator mapa po zonama (Faza 3): istraživanje i plan

Status: u izradi (2026-11-29). Brojke su polazne vrednosti za merenje, ne konačne. Odluke koje
važe vode se u [PLAN.md](PLAN.md).

## Stanje implementacije (2026-11-29, veče)
- **M0, M1 gotovi.** Alati: `tools/mapgen_batch.gd` (`--template=`, `--campaign=<id|all>`,
  `--closed` provera curenja, determinizam, CSV, slike), `--zone-check` u igri (prava nav maska).
- **Raspored:** radijalno stablo + sile + zamene bez ukrštanja veza; oblici po „skeletu“ zone
  (centar + polovine veza), pa se povezane zone uvek dodiruju; L/XL oblikuje na gruboj mreži.
  Šabloni mogu da fiksiraju zonu (`at`), da je usmere (`hint`), da se ogledaju (`mirror`) i da
  imaju odabrane seed-ove (`seeds`).
- **Granice:** šumski pojasevi (proređeni, jeftiniji za XL), reke za `bridge`/`ford` i
  `rivers` (cela granica dve obale je jedna reka, prelaz samo na mostovima).
- **M2:** logori čuvara na `guard` kapijama (`camps`), uspavane zone (`dormancy`, `zone_state.gd`).
  Uspavane zone NE diraju stanja jazbina (`dormant`/`sealed` su zastavice jazbine, agent za
  mehaniku). API za događaje: `kingdom.zones.wake_zone(id)`, `hold(id)`, `state_of(id)`; zona
  `"wake": "event"` spava dok je događaj ne probudi.
- **M3:** škrinje, svetilišta, ruševine (`Treasure`, placeholder crtež; `auto_sites`).
- **M4 delom:** nivoi po tieru i veličini (S/M kraće krive, L/XL tabela 4.1), boss po veličini x
  težini (M ublažen: 3/4/6/8/10), XP jazbine raste sa nivoom (od nivoa 3), broj jazbina po zoni
  ograničen tierom (T1 najviše 1, T2 2, T3+ 3), logori čuvara na ulaznom nivou zone, porodice
  groblja i močvare tek od T2, rast jazbina na zonskim random mapama ograničen (S 2, M 3, L 5,
  XL 8), L/XL sporiji talasi i duži mir (x1,3 / x1,5). Bot: istražuje budne zone (centri zona i
  okolina jazbina), stavlja bounty na čuvare kapija kad ima 5+ heroja. Gajevi (veprovi) tek od T2.
  Rezultati bota (Normal, 40 min igre): S 4/4 pobeda (~9 min); M oko pola partija stigne do
  bossa (ostane 1 jazbina), ostatak poraz posle 20-27 min; L i XL bot gubi posle 10-27 min (sporo
  otvara prolaze, malo zlata za bounty). Sledeće: budžet „pritiska“ po zoni (4.3) i bolji bot
  za velike mape. Sve generisane mape prolaze batch bez grešaka.
- **Budžet pritiska (4.3, prvi korak):** `ZoneGen.monster_power` / `den_threat` (HP x DPS sa
  nivoom, u vukovima nivoa 1), `zones[*].threat`, a front budan od starta (T0-T1) je ograničen
  (`FRONT_BUDGET`: S 4, M 5, L 6, XL 7); najjače jazbine fronta postaju obične vučje dok ne stane.
  Batch prikazuje `front_threat` po seed-u. Kampanja je isključena (`"budget": false`).
- **Učitavanje XL (2026-11-29 kasno):** crtanje terena 29 s → ~11 s, ukupno ~39 s → ~18 s.
  Šta: biomi na velikim mapama po blokovima 2x2 / 4x4 ćelije, keš „sme li bara“ po ćeliji bioma,
  prostorni indeks puteva i koridora, `_paint_ellipse` preskače već obojene ćelije, prsten plićaka
  samo oko ivica bara, nav maska se pravi jednom (bila je dvaput) i čita svaku drugu ćeliju na
  velikim mapama, `Game.load_nav_mask` čita bajtove. `--terrain-profile` ispisuje vreme po fazi.
  Male mape (S/M) su iste kao pre (blokovi i uzorkovanje samo od 6000 px širine).
- **Bot (pošten):** na zonskim mapama istražuje ivicu poznatog (magla), i to samo do mesta do
  kojih postoji put; uz puteve gura što dalje (put vodi ka prolazima), van puteva najbliže.
  `--bot-debug` ispisuje zastavice. L/XL: start i prsten T1 manji (bliže prve jazbine).
- **Rezultati bota posle budžeta (Normal, 40 min igre, 2026-11-29 kasno):** S 3/3 pobeda (10-15 min);
  M 2 pobede (35-38 min), 2 isteka vremena sa samo bossom živim; L 2/2 i XL 1/1 bez poraza, ali bot
  za 40 min očisti samo 2-3 jazbine (istraživanje velike mape je sporo, zlata za zastavice malo).
  Sledeće: L/XL tempo (jeftinije izviđanje ili bliže prve jazbine) i boss na M.
- **Tempo L/XL i boss na M (2026-11-29 noć):** na random L/XL je start zona otkrivena od početka
  (svoja zemlja), početno zlato x1,4 / x1,6, a prve (T1) jazbine stoje ~800 px iza prolaza umesto
  u dalekom uglu (prve jazbine sada ~1.600 px od zamka umesto ~2.800). Bot: zastavica ide ~600 px
  u mrak (ne na samu ivicu), ne ponavlja mesto koje je ostalo mračno, a kad u budnim zonama nema
  šta da izviđa, ide u uspavane (tako dolazi i do bossa na M). Pokušaj bržeg buđenja dubokih zona
  na S/M je vraćen (M je postao teži).
  Bot (Normal, jedan seed po mapi, 30-40 min): S 2/2 pobeda; M 3 pobede, 2 poraza (20-30 min);
  L i XL bot sada brzo nalazi prve jazbine, ali i dalje gubi ili ne stigne daleko za 40 min
  (L poraz u 24. min). Balans L/XL ostaje otvoren; deo problema je i grub bot.
- **Ivice bioma na L/XL** (blokovi 8/16 px) na snimku XL ne odskaču; ako korisniku zasmetaju,
  sledeći korak je dither po ivici bloka.
- **M6:** šabloni `s_star`, `m_crossroads`, `m_valley`, `l_regions`, `xl_realms`; red LAND na
  ekranu random mape. Batch (10-20 seed-ova, provera curenja): svi prolaze, XL 15/15 (~1,5 s).
- **M7 kampanja (raspored gotov, balans je posao agenta za mehaniku):** `scripts/mapgen/campaign/
  <map id>.gd` (samo raspored; `info()` ostaje u `scripts/maps/`). Mape 1-2 fiksne (seed 1000 i
  2002, zakucane zone), 3-5 šabloni M, 6-8 šabloni L. Svih 8: batch 6/6, `--zone-check` OK.

- **Veličina S (2026-11-30, odluka korisnika: S ima pola površine M):** S je sada 53×30 pločica
  (3392×1920 px, bilo 2752×1536). Veličine se igraču i u dokumentima pišu u pločicama (1 pločica =
  ćelija zone, 64 px). GV i HH: isti fiksni seed i zakucane zone, sve se srazmerno raširilo; vučje
  jazbine na GV su na ~1.240-1.420 px od zamka (bilo ~950), Bandit Camp na ~890 px (bilo ~650,
  traženo 800+); na HH Dire Den ostaje najdalji (~1.540 px). Bot: GV pobeda za ~9 min (bilo ~4),
  HH pobeda za ~9 min. `s_star`: 3-4 divljine umesto 3, budžet fronta S 5. `MapGen.BASE_SIZE`
  (2752×1536) ostaje: to je jedinica gustine dekora starog i novog generatora, ne veličina S;
  isto važi za referentnu širinu bota u `main.gd`. `SKIRMISH_MIN`, `world_map.gd` i podrazumevana
  veličina u `map_layout.gd` pripadaju starom generatoru (`--skirmish` bez zona) i nisu menjani.

### Ugovor sa sistemom događaja (agent za mehaniku)
- **Tagovi jazbina** (`den["tag"]`): GV `wolf_den` x2; HH `wolf_den`, `boar_thicket`, `dire_den`;
  Thornwood `bandit_cave`, `bandit_camp` x2, `grove_near`, `grove` x2, `elder_grove`; Troll Bridge
  `troll_cave` x2, `bandit_cave`, `wolf_den`, `wyvern_roost`; Gallows Hill `graveyard` x3, `abbey`
  (boss, NIKAD `graveyard`), `hag_marsh`; Wolfvale `wolf_king` (boss), `wolf_den` x2, `dire_den`,
  `howling_den`, `grove`, `leech_pool`, `drowned_fen`; Stonebridge `toll_cave` x3, `lord_hold`
  (boss), `bandit_cave`, `troll_cave`, `wyvern_roost`, `wolf_den`; King's Rest `bog_mother` (boss),
  `nest` (zmaj), `barrow`, `swamp` x2, `dire_den`, `grove`, `bandit_cave`, `wyvern_roost`.
  Boss jazbine imaju `family: "boss"` (ne broje se sa svojom porodicom).
- **Markeri** (`layout.data.markers`, ime → Vector2; rute → PackedVector2Array): svaka jazbina
  `lair:<i>`, tag (prva) i `<tag>_<n>`; `zone:<id>`, `gate:<a>-<b>`, `rally:<a>-<b>`. Po mapi:
  GV `chest_1`, `chest_2`; Thornwood `grove_chest_1/2`; Troll Bridge `caravan_in` (istočna ivica),
  `caravan_out` (zapadna), `route_a` (preko `bridge_1`), `route_b` (preko `bridge_2`),
  `ambush_a/b`, `river_1/2`; Gallows `abbey`; Wolfvale `king_den`; Stonebridge `bridge_1..5`,
  `toll_cave_1..3` (pećina i drži most i), `hold`; King's Rest `bog`, `nest`, `barrow`, `cage`.
- Šablon nosi `require` (markeri i broj tagova) i batch/generator ga proverava.

---

## Rezime (1 strana)

**Problem danas.** `MapGen` (port MapKit-a) pravi mapu kao jedan krug oko zamka: jazbine idu u
uglove pa na prsten, put od zamka do svake jazbine je prava linija, šume, stene i bare se
rasipaju nasumično. Na većoj mapi se broj stvari množi površinom (`area_scale`), a rastojanja
širinom (`length_scale`). Random mapa (skirmish) danas uzme nasumičan šablon iz kampanje i
razvuče ga na S/M/L/XL. Zato je L/XL „ista mapa, samo veća“: nema regiona, prolaza, nagrada za
istraživanje ni rasta težine sa udaljenošću.

**Predlog.** Novi generator `ZoneGen` radi kao generator u HoMM3, prilagođen nama:

1. **Šablon = graf zona.** Zona ima tip (start, divljina, blago, ispostava, boss, prolaz), biom,
   tier težine (T0-T5) i relativnu veličinu. Veze između zona su **kapije**: otvorene, čuvane
   (logor čudovišta u prolazu), most, zapečaćene (ključ, zadatak, nivo zamka).
2. **Raspored.** Zone se slože po mapi (graf + sila, kao VCMI), oblik zona daje Voronoi na gruboj
   mreži sa šumom, a granice čine šumski pojasevi, litice, reke i blato. Prolaz postoji samo na
   kapiji.
3. **Sadržaj iz kataloga po budžetu.** Svaka zona dobija budžet pretnje, XP-a i zlata po svom
   tieru: jazbine po biomu i nivou, čuvari kapija, škrinje, svetilišta, ruševine, napuštene
   ispostave, sela, kavezi, elitne grupe i bossovi.
4. **Ograničenja i provera.** Šablon nosi listu „mora da postoji“ (za kampanju), pravila
   rastojanja i sigurnost starta. Generator je determinističan po seed-u. Svaki korak ima
   validator i ponovni pokušaj sa izvedenim seed-om.
5. **Izlaz je isti `MapLayout`** (dodaju se `zones`, `links`, `sites`), pa `terrain.gd` crta mapu
   kao i do sada. Biomi dolaze iz zona umesto samo oko jazbina.

**Ključni rizik:** u classic AI-ju **svako** čudovište ide na grad. Zone onda ne znače ništa,
jer bi jazbine iz zona T4 slale Lv15 kripove na početni grad. Zato je „uspavana zona“ deo plana
od početka (M2): jazbine van otključanih zona čuvaju teritoriju i ne napadaju grad, a talasi
dolaze samo iz probuđenih zona.

**Veličine.** S: 4-6 zona (zvezda), M: 7-10 (zvezda sa prstenom), L: 12-16 (regioni sa
ciklusima, 1 ispostava), XL: 20-28 (4 regiona, 2-3 ispostave, finalni boss Lv25-30, na Extra Hard
zmaj Lv30). Za 15-20 h na XL: zone se otvaraju postepeno, ispostave nose drugi grad, a tier T5
i sub-bossovi daju sadržaj za kasnu igru.

**Kampanja.** Svaka od 8 mapa postaje šablon sa fiksnim identitetom (veličina, oblik grafa,
dominantni biom, obavezne jazbine/bossovi/reka, ono što mapa uvodi), a raspored i sporedni
sadržaj su nasumični pri svakom startu. Mape 3-5 prelaze na M, a 6-8 na L (PLAN).

**Nov sadržaj koji traži art:** škrinja (2 veličine), svetilište, ulaz u ruševine/kriptu,
napuštena ispostava (ruina tvrđave → ispostava), kavez/zatvor, malo selo (ili sklopljeno od
postojećih prop-ova). Bez novog arta ide: čuvari kapija, elitne grupe (B10), rivalska dvorana
(B7, art Bandit Lord-a), mostovi i gazovi, logori (vatra, totem, lobanje već postoje kao prop-ovi).

**Faze (svaka se može testirati):** M0 alati (pregled zona, batch provera) → M1 graf zona +
raspored sa postojećim jazbinama → M2 kapije, čuvari, uspavane zone → M3 mesta (škrinje,
svetilišta, ruševine) → M4 tierovi, budžeti, težine, metrike po zoni → M5 ispostave (drugi grad)
→ M6 šabloni po veličini S-XL → M7 kampanja na šablonima → M8 kasna igra (događaji, rivalske
dvorane, zadaci).

**Za odluku korisnika** (detalji u odeljku 11): uslov pobede na L/XL (sve jazbine ili samo
bossovi), uspavane zone u classic AI-ju, ko dobija zlato iz škrinja, da li ispostava traži zamak
Lv3 i koji art za nova mesta.

---

## 1. Šta danas postoji (polazna tačka)

| Deo | Fajl | Šta radi | Šta fali za zone |
|---|---|---|---|
| Ugovor mape | `scripts/map_layout.gd` | čisti podaci: `town`, `dens`, `roads`, `forests`, `water`, `bridges`, `patches`, `obstacles`, `theme`, `data` (decor, paths, biome) | zone, veze/kapije, mesta (sites), stanje zona |
| Generator | `scripts/map_gen.gd` | `pick_spot` (corner/edge/ring), `place_dens` (prvo uglovi, pa prsten, pravi put od zamka), `keep_clear`, `forest`, `cluster`, `river` (+ mostovi gde put seče reku), prostorni hash blokera | maska zone u `pick_spot`, granice, prolazi, budžeti |
| Šabloni mapa | `scripts/maps/*.gd` | `info()` (ime, zlato, talasi, otključavanja, boss) + `generate(kit)` imperativno | deklarativni opis, „mora da postoji“ |
| Teren | `scripts/terrain.gd` | crta tlo iz layout-a; biomi groblje/planina/močvara kao krugovi oko jazbina (`BIOME_OF_LAIR`, `BIOME_RADIUS` ~430 px), opcioni dominantni biom (`layout.data["biome"]`); streaming na širini ≥ 6000 px | biomi po zoni, recepti za granice |
| Boss | `main.gd::_place_boss_lair` | boss jazbina zamenjuje NAJDALJU jazbinu; random: Hard+ = „auto“ boss, Extra Hard + zmaj Lv30 | boss u boss zoni po šablonu |
| Težina | `scripts/difficulty.gd` | množioci: zlato, grace, HP jazbina, +nivoi, talasi | nivo po zoni (tier), gustina sadržaja |
| Veličine | `session.gd::SIZES` | u pločicama (1 pločica = 64 px): S 53×30, M 75×42, L 150×84, XL 225×126; `random_settings.generator = "classic"` | `"zones"` + izbor šablona |
| Velike mape | `terrain_streamer.gd`, `sim_lod.gd`, `autosave.gd` | streaming prop-ova, uspavljivanje dalekih čudovišta, autosave | (dovoljno za XL) |
| Pregled | `layout_preview.gd`, `--layout-png` | slika layout-a | zone, kapije, tierovi, mesta |

Sadržaj koji već imamo:

| Porodica (lair) | Neprijatelji | Biom terena | Boss jazbina (art postoji) |
|---|---|---|---|
| `lair` (Wolf Den) | wolf, dire_wolf | (nema) | `wolf_king_den` (Wolf King) |
| `sacred_grove` | wild_boar, wolf, forest_spirit | šuma | `wolf_king_den` |
| `cave` | bandit, bandit_archer, cave_troll | planina | `bandit_lord_hold` (Bandit Lord) |
| `graveyard` | skeleton, ghoul, wraith | groblje | `bone_abbot_abbey` (Bone Abbot) |
| `swamp_lair` | drowner, bog_hag, giant_leech, toad | močvara | `bog_mother_lair` (Bog Mother, 4 stadijuma) |
| `wyvern_roost` | wyvern | planina (litice) | `dragon_lair` (Three-Headed Dragon) |

Jazbine imaju art za nivoe 1-3 (neke i 4). Nivoi: heroji 1-20 (`XP_TO_LEVEL`), čudovišta 1-30
(`MONSTER_MAX_LEVEL`), a čudovište nivoa M ≈ heroj nivoa M.

---

## 2. Istraživanje: šta rade dobri generatori i šta uzimamo

### 2.1 Heroes of Might and Magic III (RMG, HotA, VCMI)
- **Šablon je graf zona.** Zona ima tip (početak igrača, početak računara, blago, prolaz
  „junction“, zapečaćena), relativnu veličinu, gradove, rudnike, jačinu čudovišta
  (weak/normal/strong) i do 3 opsega blaga (min, max, gustina). Veze imaju vrednost čuvara
  (u hiljadama), a tipovi su čuvana, široka (bez čuvara), granična straža (ključ iz šatora) i
  fiktivna (samo utiče na raspored).
- **Raspored (VCMI):** graf rastojanja → početni raspored na mreži → simulacija sila
  (Fruchterman-Reingold) sa hlađenjem i povremenom zamenom loše postavljenih zona → oblici zona
  iz Penrose pločica dodeljenih najbližoj zoni → veze na susednim granicama (čuvar + put) →
  slobodni putevi od centra zone → blago od najvrednijeg ka najmanjem, što dalje od postojećeg,
  bez zatvaranja ostrva → prepreke popunjavaju ostatak.
- **Čuvar raste sa vrednošću:** jačina čuvara blaga ili veze sledi vrednost onoga što čuva (pragovi
  i koeficijenti). Ispod praga nema čuvara.
- **Šabloni po veličini:** šablon ima `minSize`/`maxSize` (S..XL). Mali šablon se ne razvlači na
  veliku mapu.
- **Uzimamo:** graf zona, tipove zona i kapija, čuvar srazmeran vrednosti, blago po opsezima i
  gustini, raspored silama, šablone vezane za veličinu, redosled „važno prvo, prepreke na kraju“.
- **Ne uzimamo:** više igrača i simetriju, rudnike i 7 resursa (imamo samo zlato), teleporte i
  podzemlje.

### 2.2 HoMM5/7
- Isti model zona i veza, sa poznatim problemima: zone ispadnu van planiranog mesta (centar nije
  u centru) i put ide „kako hoće“.
- **Pouka:** mesto starta i ključnih zona treba **zadati** (sidra: centar, ivica, ugao), a ne
  očekivati da ih sila postavi. Posle rasporeda ide validator koji odbacuje loš raspored.

### 2.3 Age of Empires II (RMS skripte)
- Skripta ide redom po sekcijama: igrači i zemlje (`create_player_lands`, `base_size`,
  `land_percent`, zone), elevacija, litice, teren, veze (`CONNECTION_GENERATION`), objekti
  (`create_object` sa `min/max_distance_to_players`, izbegavanjem šume i grupisanjem).
- Fer start je pravilo skripte: svaki igrač dobija isti „paket“ blizu (zlato, kamen, hrana) na
  kontrolisanom rastojanju.
- **Uzimamo:** sekcije u fiksnom redu (naš MapGen već tako radi), **paket starta** (garantovane
  stvari u krugu oko zamka: 2 lake jazbine u dometu, 1-2 mala blaga, prostor za gradnju) i
  rastojanja „min/max od zamka“ za svaku stavku.

### 2.4 Civilization (map skripte, AssignStartingPlots)
- Start se bira po plodnosti, ne po površini. Strateški resursi se garantuju u nekoliko polja oko
  starta, a bonus resursi oko starta idu po drugim pravilima nego na ostatku mape.
- **Uzimamo:** posebna pravila za blizinu starta naspram ostatka mape i ocenu kvaliteta starta
  (zbir dostupne XP/zlata u prvih N px puta naspram pritiska).

### 2.5 Dwarf Fortress i RimWorld (biomi i lokacije)
- DF: biom nastaje iz polja (visina, kiša, temperatura, drenaža, „divljina“/savagery).
  Divljina određuje opasnost i gde civilizacije ne mogu da se nasele, a varijansa daje krpičastiji
  svet.
- RimWorld: svet od pločica sa biomima, a lokalna mapa se pravi nizom koraka (GenStep) u fiksnom
  redu.
- **Uzimamo:** zona ima **biom i „divljinu“** (tier). Divljina raste sa udaljenošću od starta i
  bira porodicu i nivo jazbina. Biom ne pravimo simulacijom klime (preskupo, bez koristi u
  igri), nego ga bira šablon ili pravilo („planina pored močvare ne“).

### 2.6 Diablo i roguelike tamnice (lock-and-key, tempo)
- Diablo 1: generiše pa proverava, a ako se cela tamnica ne može preći („lockout“), kreće ispočetka.
- Lock-and-key: prolaz je zaključan ključem koji se nalazi u drugom delu. Brava može biti tvrda
  (bez ključa nema prolaza) ili meka (može i bez nje, ali skupo).
- **Uzimamo:** proveru prohodnosti uz retry, kao i meke brave (jak čuvar) i tvrde brave (ključ iz
  mesta zadatka, nivo zamka) kao tipove kapija.

### 2.7 Spelunky (šabloni + slučajnost)
- Mreža 4×4 soba: prvo se napravi garantovani put rešenja, pa se svakoj sobi dodeli šablon tipa
  (8-16 po tipu). Šablon ima fiksne i verovatnosne pločice.
- **Uzimamo:** „prvo kostur koji garantuje igrivost (graf zona i put kroz kapije), pa sadržaj“ i
  **set-piece šablone** za lokalni detalj (logor čuvara, groblje, selo, ruševine) sa fiksnim i
  verovatnosnim tačkama. To je jeftinije i kontrolisanije od WFC-a.

### 2.8 Misije i prostori (Dormans), ciklična generacija (Unexplored)
- Dormans (FDG 2010): prvo se generiše **misija** (graf zadataka: ključ → brava → boss), pa se
  **prostor** pravi da je primi. Za oboje se koriste gramatike grafova.
- Ciklična generacija (Joris Dormans, Unexplored): umesto stabla puteva pravi **cikluse**. Od
  starta do cilja postoje dva puta, jedan često sa bravom ili prečicom nazad. Igra se tako
  ne svodi na „ćorsokak pa nazad“, a tempo ima luk. (Izvori koje sam našao pripisuju metodu
  Dormansu; nisam našao rad Ryan-a Mendiole o tome.)
- **Uzimamo:** šablon opisuje i **misiju** (koja kapija traži šta, gde je ključ, gde je boss), a
  ne samo prostor. Na L/XL je bar **jedan ciklus po regionu**: dve kapije do iste dublje zone,
  jedna jaka, druga duža ili zaključana. To daje izbor i manje praznog hoda.

### 2.9 Wave Function Collapse (lokalni detalj)
- WFC slaže pločice po pravilima susedstva iz primera. Dobar je za lokalne uzorke (zidovi
  ruševine, raspored groblja), ali je spor na velikim površinama i teško se kontroliše.
- **Odluka:** ne za raspored zona. Eventualno kasnije za unutrašnjost set-piece-a (ruševine,
  groblja). Za početak ga zamenjuju set-piece šabloni iz 2.7.

### 2.10 Majesty
- Majesty ima misije sa fiksnim ciljem na mapama čiji je raspored nasumičan i slobodnu igru sa
  podešavanjima (veličina, težina). Jazbine se šire i jačaju vremenom, a heroji idu za nagradama.
- **Pouka za nas:** identitet misije čine cilj i pretnja, a ne tačan raspored. To je isti
  princip kao naš „šablon kampanje sa ograničenjima“. Ono što Majesty nema, a mi hoćemo, su
  regioni i rast težine sa udaljenošću (HoMM).

### 2.11 Opšte pouke (Kate Compton i drugi)
- Generator treba da ima merljiv izlaz i „inventar“ onoga što može da napravi. Bez metrika ne
  zna se da li je 1000 mapa zaista različito ili je to „10.000 činija ovsene kaše“.
- **Uzimamo:** batch generisanje sa statistikom i slikama (M0) pre bilo kakvog novog sadržaja.

---

## 3. Pojmovi našeg generatora

### 3.1 Šablon (template)
Šablon je GDScript rečnik u `scripts/mapgen/templates/<id>.gd` (kao `maps/*.gd`: komentari,
statička provera, bez JSON parsera). Sastoji se od:

| Polje | Primer | Značenje |
|---|---|---|
| `id`, `name` | `"m_crossroads"` | ime šablona |
| `sizes` | `["M"]` | veličine za koje važi (nema razvlačenja) |
| `start` | `{"anchor": "center"}` ili `"edge"`, `"corner"` | gde je zamak |
| `zones` | lista zona (3.2) | |
| `links` | lista veza (3.3) | |
| `regions` | `[{"zones": [...], "biome": "swamp"}]` | grupa zona sa zajedničkim biomom (L/XL) |
| `must` | lista obaveznog sadržaja (3.5) | za kampanju i „potpis“ šablona |
| `rules` | `{"river": "border:start|wild_e", "max_lairs_near_start": 2}` | dodatna ograničenja |
| `victory` | `{"all_of": ["bosses"], "any_of": [...]}` | uslov pobede (B2) |

### 3.2 Zona

| Polje | Vrednosti | Napomena |
|---|---|---|
| `type` | `start`, `wild`, `treasure`, `outpost`, `boss`, `junction`, `village` | određuje šta se puni (tabela ispod) |
| `tier` | 0-5 | težina (odeljak 4) |
| `size` | relativno, npr. 1.0 | udeo površine |
| `biome` | `meadow`, `forest`, `mountain`, `graveyard`, `swamp`, `river` ili `"any"` | bira porodice jazbina, teren i dekor |
| `anchor` | `"corner"`, `"edge"`, `"far"`, `"near_start"` | sidro za raspored (HoMM5 pouka) |
| `count` | `[2, 3]` | grupa istih zona (npr. 2-3 divljine T1) |
| `content` | dodatne stavke | npr. `{"site": "shrine"}` |

| Tip zone | Puni se sa | Primer |
|---|---|---|
| start | zamak, prostor za gradnju, 0 jazbina, 1-2 mala blaga, put do kapija | uvek T0 |
| wild | jazbine po biomu i budžetu, malo blaga, čuvari na kapijama ka dubljim zonama | glavnina mape |
| treasure | 0-1 jazbina, bogata mesta (velika škrinja, svetilište, ruševine), jaki čuvari | „nagrada iza zida“ |
| outpost | napuštena ispostava (claim), 1-2 jazbine okolo | drugi grad (M5) |
| boss | boss jazbina + elitna pratnja, nagrada | najdublja zona |
| junction | uzak prolaz, bez jazbina; čuvar ili most | uska grla (HoMM junction) |
| village | neutralno selo (prihod, zadatak), 1 jazbina koja ga ugrožava | sporedni cilj |

### 3.3 Veze i kapije

| `gate` | Šta je na mapi | Kako se otvara | Postojeći delovi | Art |
|---|---|---|---|---|
| `open` | širok prirodan prolaz | uvek otvoren | keep_clear koridor | ne treba |
| `guard` | logor čudovišta u uskom prolazu (stalna grupa, ne raste) | ubiti čuvare (bounty na logor) | čudovišta, B10 elite, prop-ovi vatra/totem | ne treba |
| `bridge` | reka je granica, most je prolaz (opciono čuvan) | otvoren ili čuvar | `river()`, `bridges`, plićak u terenu | ne treba |
| `ford` | plićak preko reke, sporiji | uvek | SHALLOWS u terenu | ne treba |
| `sealed` | barikada, srušen most ili zaključana kapija | ključ (B5) iz mesta zadatka, nivo zamka, dan (B1/B3) | B3 okidači | **barikada/kapija** |
| `toll` | rivalska dvorana na prolazu (B7) | uništiti dvoranu | art Bandit Lord hold | ne treba |

Veza ima i `strength` (snaga čuvara u jedinicama pritiska, 4.3), `width` (uzak 140-220 px,
širok 400+ px) i `road` (da li glavni put prolazi tuda: putevi idu kroz kapije između zona i do
ispostava/sela, **nikad do jazbina**, prema PLAN-u).

### 3.4 Katalog sadržaja

| Stavka | Šta radi u igri | Zona/tier | Gradivni blok | Postoji? |
|---|---|---|---|---|
| Jazbina (6 porodica, nivo 1-4) | rađa čudovišta, cilj za bounty | wild, boss | postoji | da |
| Boss jazbina (5) | boss + pratnja, obavezan cilj | boss | postoji (B8 delimično) | da |
| Čuvar kapije | grupa 2-8 čudovišta, bez rađanja, drži prolaz | kapija | novo, mali kod (monster „sentinel“) | da (art) |
| Elitna grupa | jako čudovište sa imenom („Troll Elder“) | T2+ | B10 | da (art) |
| Škrinja / gomila blaga | zlato (i kasnije predmet) heroju koji je otvori; deo riznici | sve, vrednost po tieru | slično `LootBag` | **ne** |
| Svetilište | jednokratni ili ponovljivi blagoslov: XP, privremeni bonus, lečenje | T1+ | B4 | **ne** |
| Ruševine / kripta | čuvano mesto: XP + blago + šansa za predmet; može biti ključ za kapiju | T2+ | B4 + B5 | delom (ruins i crypt prop-ovi) |
| Napuštena ispostava | očisti čuvare → osnuj drugi grad (zamak Lv3) | outpost | novo (M5) | **ne** |
| Neutralno selo | prihod dok stoji; jazbina u blizini ga napada; zadatak | village | B3/B4 | delom (well, cart, fence, haybale) |
| Kavez / zatvor | oslobađa heroja (izuzetak koji PLAN dozvoljava uz razlog) | T2+ | B6 | **ne** |
| Rivalska dvorana | krade, šalje bande, drži kapiju | T3+ | B7 | da (bandit hold) |
| Osmatračnica | otkriva maglu u krugu kad je heroj poseti | sve | malo koda | delom (ruševna kula, tint) |
| Reke, mostovi, gazovi, litice | granice i uska grla | — | postoji | da |
| Lutajući boss / karavan (događaj) | okidač po vremenu | XL kasna igra | B3 | da (art) |

### 3.5 „Mora da postoji“ (constraints)
Lista stavki koje generator **mora** da postavi, uz uslove:
```
"must": [
    {"lair": "cave", "count": 2, "zone": {"biome": "mountain"}},
    {"lair": "wyvern_roost", "zone": {"tier": ">=2"}},
    {"boss": "bandit_lord_hold", "zone": {"type": "boss"}},
    {"feature": "river", "between": ["start", "far_bank"]},
    {"site": "shrine", "count": [1, 2]},
]
```
Redosled punjenja: `must` → sadržaj tipa zone → budžet ostatka → dekor. Ako `must` ne može da
se ispuni, to je greška validacije (retry), a ne tiho preskakanje.

### 3.6 Redosled generisanja (pipeline)

```
template ──► 1 razreši (count, biome "any", tier offset po težini)
         ──► 2 raspored zona (sidra + sila) ──► 3 oblici (Voronoi na mreži 64 px + šum)
         ──► 4 granice i kapije (šuma/litica/reka/blato; prolaz samo na kapiji)
         ──► [provera prohodnosti; retry 2-4]
         ──► 5 zamak + paket starta ──► 6 must ──► 7 jazbine po budžetu
         ──► 8 čuvari kapija ──► 9 mesta i blago ──► 10 putevi (kroz kapije)
         ──► 11 dekor po biomu zone (postojeći kit: forest/cluster/scatter/patch)
         ──► [validatori; retry koraka 5-11 sa novim pod-seed-om]
         ──► MapLayout (+ zones, links, sites, data.biome_regions)
```

- **Raspored (2):** start i zone sa sidrom se postave prvo. Ostale zone idu po BFS dubini od
  starta (dublje = dalje). Sledi 100-300 iteracija sile: veze privlače, sve zone se odbijaju,
  zid mape odbija. Na kraju proba zamena parova koji smanjuju dužinu veza (VCMI).
- **Oblici (3):** ponderisan Voronoi na gruboj mreži (64 px: XL ima 225×127 ≈ 28k ćelija), sa
  pomeranjem koordinata po šumu za organske ivice. Ostrva ćelija jedne zone se pripoje susedu.
  Zona koja nije susedna sa zonom s kojom mora biti povezana → retry rasporeda.
- **Granice (4):** ćelija na granici dve zone bez veze postaje zid po paru bioma: šuma↔šuma =
  gust šumski pojas (`forest`), planina = litice/stene (`cluster` cliff/rock), močvara = blato i
  bare, a reka po šablonu = `river()`. Na kapiji se otvara koridor (`keep_clear_line`) širine
  `width`. Ivica mape ostaje `forest_border`.
- **Putevi (10):** glavni put ide od zamka kroz `road: true` kapije do ispostava i sela. Nevidljive
  staze (`data.paths`) idu od kapije do jazbine unutar zone, a ne pravom linijom od zamka.

### 3.7 Determinizam, validacija i retry
- Jedan glavni seed. Svaki korak i svaka zona dobijaju **izveden seed**
  `hash(seed, korak, zona_id, pokušaj)`, pa retry jednog koraka ne menja ostale, a ista
  kombinacija seed + šablon + verzija generatora uvek daje istu mapu.
- `layout.data["gen"] = {"template": id, "version": N, "retries": {...}}`. Save čuva verziju. Ako
  se verzija promenila, nastavak upozori (danas se layout ponovo pravi iz seed-a pri nastavku).
- **Validatori** (svaki vraća razlog, ispisuje se u logu i u batch izveštaju):

| Validator | Pravilo |
|---|---|
| prohodnost | flood fill na nav maski: iz zamka se kroz kapije stiže do svake zone, jazbine i mesta |
| zatvorenost | bez kapije nema prolaza između zona (granica nije „šupljikava“) |
| start | nema jazbine bliže od `BUILD_DEN_CLEARANCE` + 300 px; domet kule ne dohvata jazbinu; 2-3 cilja T1 dostupna bez čuvara |
| tier po dubini | tier zone ≥ tier roditelja na najkraćem putu (rast težine sa udaljenošću) |
| budžet | pretnja/XP/zlato po zoni u ±15% od cilja |
| must | svaka stavka postavljena i ispunjava uslov zone |
| boss | boss zona je najdublja (ili označena) i nije susedna startu |
| razmak | mesta i jazbine ne preklapaju čistine (`DEN_CLEARANCE`) |
| performanse | broj prepreka i dekora ispod granice po veličini (XL) |

- Retry: korak 2-4 do 4 puta, korak 5-11 do 3 puta. Posle toga ide ceo pokušaj sa `seed + 1`
  (zapisano u logu, i dalje determinističan).

---

## 4. Težina i tempo

### 4.1 Tier zone naspram nivoa heroja i čudovišta
Čudovište nivoa M ≈ heroj nivoa M (PLAN). Tier daje opseg nivoa jazbina i čuvara u zoni:

| Tier | Nivo čudovišta (Normal) | Ciljni nivo heroja pri ulasku → izlasku | `lair_level` (art) | Gde |
|---|---|---|---|---|
| T0 | — (nema jazbina) | 1 | — | start |
| T1 | 1-3 | 1 → 4 | 1 | sve veličine |
| T2 | 3-7 | 4 → 8 | 1-2 | S (1 zona), M+ |
| T3 | 7-12 | 8 → 12 | 2 | M (1-2), L+ |
| T4 | 12-18 | 12 → 16 | 2-3 | L, XL |
| T5 | 18-25 | 16 → 20 | 3 | XL |
| Boss | po veličini i težini (4.5) | — | boss stadijum | sve |

Nivo heroja 11-20 je prema PLAN-u samo za velike random mape. To se slaže: T4/T5 postoje samo
na L/XL.

### 4.2 Budžet XP-a po tieru
Iz `XP_TO_LEVEL`: od Lv1 do Lv4 treba 240 XP po heroju, od 4 do 8 880, od 8 do 12 2.480, od 12
do 16 7.400, a od 16 do 20 15.000. Za grupu od ~4 aktivna heroja to je ukupni XP koji zone
jednog tiera treba da daju:

| Tier | XP po heroju | XP za grupu (×4, +25% za gubitke) | Izvori (gruba podela) |
|---|---|---|---|
| T1 | 240 | ~1.200 | jazbine 40%, kripovi 50%, mesta 10% |
| T2 | 880 | ~4.400 | 35 / 50 / 15% |
| T3 | 2.480 | ~12.000 | 30 / 50 / 20% |
| T4 | 7.400 | ~37.000 | 25 / 50 / 25% |
| T5 | 15.000 | ~75.000 | 25 / 45 / 30% (+ bossovi) |

Kad tier ima više zona (L/XL), budžet se deli srazmerno veličini zone.

**Posledica za balans (predlog, ne odluka):** jazbina danas daje 150 × `lair_level` XP. Za T4/T5
to je zanemarljivo, pa XP jazbine treba vezati i za nivo čudovišta (npr.
`150 × lair_level × (1 + nivo/5)`), a svetilišta i ruševine dati kao izvor XP-a u visokim
tierovima.

### 4.3 Pritisak (indeks iz BALANCE-AUDIT-2, 7.2) po zoni
- `pritisak(zona) = Σ max_alive × snaga(nivo) po jazbinama`, u jedinicama Warrior-a Lv1
  (snaga = `HP × DPS`, Lanchester).
- **Otvoreni front** = zone koje su budne na početku (start + zone iza `open` kapija). Pravilo
  za početak partije, po težini:

| Težina | Odnos front/vojska na kraju grace-a | Uporedi (kampanja) |
|---|---|---|
| Easy | ≤ 0,2 | GV 0,11 |
| Normal | ~0,3 | SW/GH |
| Hard | ~0,4 | WV |
| Expert | ~0,5 | SB |
| Extra Hard | ~0,55 | KR |

- **Dublje zone:** odnos se meri prema očekivanoj vojsci u trenutku dolaska:
  `4-6 heroja × snaga(ulazni nivo tiera)`. Ciljni odnos je 0,3-0,6 (dublje = više).
- **Čuvar kapije:** snaga čuvara ≈ 0,5-1,0 × pritisak zone koju čuva, tako da otvaranje kapije
  bude „ispit“ za ulazni nivo te zone (HoMM: čuvar sledi vrednost).

### 4.4 Budžet zlata (blago)
Vrednost blaga po tieru prati cene opreme (40 / 100 / 250 / 600 / 1.500 / 3.500), tako da
blago jednog tiera kupuje sledeći nivo opreme:

| Tier | Mala škrinja | Velika / ruševine | Broj po zoni (gustina) |
|---|---|---|---|
| T0 | 30-60 | — | 1-2 |
| T1 | 50-120 | 150-250 | 2-3 |
| T2 | 120-300 | 300-600 | 2-4 |
| T3 | 300-700 | 700-1.500 | 2-4 |
| T4 | 700-1.500 | 1.500-3.000 | 2-3 |
| T5 | 1.500-3.000 | 3.000-6.000 | 2-3 |

Otvoreno pitanje: zlato iz škrinje ide heroju (pohlepni idu prvi, troše u gradu, porez se vraća)
ili deo ide riznici. Predlog: 70% heroju, 30% riznici, kao kod nagrada.

### 4.5 Težine za random mape
Tier ostaje isti, menja se njegov sadržaj. `Difficulty.apply` ostaje za ekonomiju i talase, ali
nivoe jazbina za zone čita `ZoneGen` (već najavljeno u komentaru `difficulty.gd`).

| Težina | Nivo u tieru | Snaga čuvara | Blago | Gustina jazbina | Boss (S / M / L / XL) |
|---|---|---|---|---|---|
| Easy | −1 | ×0,7 | ×1,3 | ×0,8 | 2 / 4 / 10 / 18 |
| Normal | 0 | ×1,0 | ×1,0 | ×1,0 | 3 / 6 / 14 / 22 |
| Hard | +1 | ×1,25 | ×0,9 | ×1,1 | 5 / 8 / 17 / 25 |
| Expert | +2 | ×1,5 | ×0,8 | ×1,2 | 7 / 10 / 20 / 28 |
| Extra Hard | +3 | ×1,8 | ×0,7 | ×1,3 | 9 / 12 / 23 / 30 + **zmaj Lv30** |

Za S su to postojeće vrednosti (`BOSS_LEVEL_BY_DIFFICULTY` = 2, 3, 5, 7, 9). Danas Extra Hard
stavlja zmaja Lv30 na svaku veličinu, pa i na S, gde heroji retko pređu Lv6. Predlog: zmaj Lv30
samo na XL, a na S/M zmaj prati kolonu bossa (ili se ne pojavljuje na S).

### 4.6 Tempo i buđenje zona (ključno za classic AI)
- Zona ima stanje: `dormant` → `awake` → `cleared`.
  - **Dormant:** jazbine rađaju do `max_alive` i drže teritoriju (leash postoji:
    `MONSTER_LEASH`), ne idu na grad, ne rastu i ne šalju talase. `SimLod` ih ionako uspava.
  - **Awake:** zona se budi kad kapija ka njoj padne, kad heroj uđe u nju ili posle tajmera
    (meki rok, npr. „posle 90 min se budi sama“). Tek tada važe classic pravila (napad na grad)
    i rast.
  - **Cleared:** sve jazbine zone su uništene. To je metrika i okidač (B3).
- Talasi (`Kingdom._update_raids`) biraju izvor samo među budnim zonama. Nivo talasa prati
  najviši budni tier, a ne samo vreme.
- `den_growth` danas raste globalno (do 20 na skirmish-u). Predlog: rast **po zoni**, sa
  granicom +2 iznad gornjeg nivoa tiera, i samo u budnim zonama. Tako odugovlačenje kažnjava
  ono što je otvoreno, a ne čitavu mapu.

---

## 5. Šabloni po veličini

Površina i broj zona (orijentir: zona T1 je ~800-1.200 px u prečniku, što je 2-3 vidna polja
zamka od 420 px):

| Veličina | Svet (px) | Zone | Tierovi | Oblik | Ispostave | Boss | Cilj trajanja |
|---|---|---|---|---|---|---|---|
| S | 53×30 pločica (3392×1920 px) | 4-6 | T0-T2 | zvezda | 0 | 1 (Hard+) | 20-40 min |
| M | 75×42 pločica (4800×2688 px) | 7-10 | T0-T3 | zvezda + prsten | 0 | 1 | 1-2 h |
| L | 150×84 pločica (9600×5376 px) | 12-16 | T0-T4 | regioni sa ciklusima | 1 | 1-2 + mini | 3-6 h |
| XL | 225×126 pločica (14400×8096 px) | 20-28 | T0-T5 | 4 regiona + srce | 2-3 | 2-3 + 3-4 mini | 15-20 h |

### 5.1 S: „Zvezda“ (s_star)
```
          [W1 T1 forest]
               |o
[W2 T1] --o-- [START T0] --o-- [W3 T1 meadow]
               |g
          [W4 T2 any]  (Hard+: boss jazbina ovde)
o = open, g = guard
```
Igra se kao danas, ali sa jednim čuvanim prolazom i malim blagom u svakoj zoni.

### 5.2 M: „Raskrsnica“ (m_crossroads) i „Rečna dolina“ (m_valley)
```
m_crossroads:                         m_valley (lanac, reka je granica):
   [W T1]--o--[START]--o--[W T1]      [START T0]=o=[W T1]=b=[W T2]=b=[W T2]=g=[BOSS T3]
     |g        |o         |g                     \______g____[TREASURE T2]
   [W T2]--g--[W T1]--g--[W T2]       b = most (bridge), g = čuvar
      \         |g        /
       \---g-[BOSS T3]-g-/            (jedan ciklus: do bossa sa dve strane)
```

### 5.3 L: „Tri regiona“ (l_regions)
```
             [START T0]
            /o    |o    \o
      [W T1]   [W T1]   [W T1]
        |g       |g        |g
  ┌─ region A ─┐ ┌ outpost ┐ ┌─ region B ─┐
  │ forest T2  │ │OUTPOST T2│ │ swamp T2  │
  │ W T2 ─ W T3│─g─  ...   ─g─│ W T2─W T3 │
  └────┬───────┘ └────┬────┘ └─────┬─────┘
       g              g            g
  [TREASURE T3]──g──[BOSS T4]──g──[W T3 mountain]
```
Svaki region ima ciklus (dva ulaza), a boss zona se otvara sa dve strane.

### 5.4 XL: „Četiri kraljevstva“ (xl_realms), 15-20 h
```
                       [START T0] + 3 zone T1 (prsten oko starta)
                 ┌──────────┼───────────┬──────────┐
            g/b  │          g           g          │ g
     REGION 1 (forest)  REGION 2 (swamp)  REGION 3 (mountain)  REGION 4 (graveyard)
     T2→T3, 4-5 zona    T2→T3            T3→T4                 T3→T4
     ispostava A        mini-boss Bog    ispostava B,          mini-boss Bone Abbot
     mini-boss Wolf K.  Mother (L3)      rivalska dvorana      selo + kavez
                 └──────g────┴─────g─────┴──────g────┘
                           [SRCE: T5, 3-4 zone]
                           sealed kapija: 2 od 4 ključa iz regiona
                           [BOSS T5: zmaj Lv25-30, Extra Hard Lv30]
```

**Kako XL nosi 15-20 h:**

| Sat igre (orijentir) | Šta se otvara | Nivo heroja | Novo |
|---|---|---|---|
| 0-2 | start + prsten T1 | 1-4 | osnovna petlja, prve škrinje |
| 2-5 | 1-2 regiona T2, prva ispostava | 4-8 | čuvari, svetilišta, zamak Lv2-3 |
| 5-10 | dubina regiona T3, druga ispostava | 8-12 | mini-bossovi, ruševine sa ključem, rivalska dvorana |
| 10-15 | regioni T4 | 12-16 | elite, gilde Lv4, oprema 5-6 |
| 15-20 | srce T5 | 16-20 | finalni boss(ovi), lutajući boss (B3) |

Mehanizmi:
- **Ispostave (drugi grad):** odluka iz PLAN-a, „kad grad dostigne Lv3“. Ispostava skraćuje put
  do dalekog fronta (heroji se odmaraju i kupuju bliže), daje prihod i novo mesto za gradnju
  (`Kingdom.build_areas()` već podržava više krugova). Druga pijaca je dozvoljena uz ispostavu
  (PLAN).
- **Postepeno otvaranje:** čuvari po tieru, tvrde brave (ključ iz ruševina u regionu) za srce,
  meki tajmeri buđenja.
- **Kasna igra:** T5 zone, elitne grupe, rivalske dvorane, lutajući boss i karavan (B3), skupa
  oprema i usluge kao odvod zlata.
- **Bez nadoknade za „prazan hod“:** ciklusi u regionima i putevi kroz kapije do ispostava.

### 5.5 Uslov pobede na L/XL
Danas je pobeda „sve jazbine + boss“. Na XL sa 40-60 jazbina to znači sate čišćenja posle
odluke. Predlog (B2): `all_of: [svi bossovi]` + `any_of: [80% jazbina, sve jazbine u srcu]`.
**Traži odluku korisnika** (PLAN kaže da su bossovi obavezni, a to ostaje).

---

## 6. Kampanja kao šabloni

Identitet mape čine veličina, oblik grafa, dominantni biom, potpis (reka, mostovi, dolina),
obavezne jazbine i bossovi i ono što mapa uvodi (`info()["new"]`, otključavanja). Nasumični su
raspored zona, mesto jazbina u zoni, sporedna mesta, blago i dekor. `info()` ostaje kakav je
(zlato, talasi, otključavanja, intro kartice), a `generate(kit)` se zamenjuje sa `template()`.

| # | Mapa | Vel. | Oblik | Zone | Potpis / „must“ | Nivoi |
|---|---|---|---|---|---|---|
| 1 | Green Valley | S | zvezda | start + 2-3 T1 | 2 vučje jazbine u različitim zonama; nema čuvara (tutorijal); 1-2 male škrinje | 1-2 |
| 2 | Howling Hills | S | zvezda | start + 3 T1 + 1 T2 | Dire Den, Boar Thicket; **prvi čuvani prolaz** (vukovi) | 1-3 |
| 3 | Spider Woods | M | zvezda + prsten | 6-7, šuma dominantna | Elder Grove (lair 2) u najdubljoj zoni, 2 groves, bandit cave; 1 svetilište | 1-5 |
| 4 | Troll Bridge | M | lanac preko reke | 7-8 | reka između start obale i daleke obale; 2-3 mosta, jedan čuvan („Under the Bridge“); 2 troll cave, bandit cave, wolf den, wyvern roost na planini | 1-6 |
| 5 | Gallows Hill | M | zvezda + prsten | 7-8, groblje dominantno | 3 groblja, Hag's Marsh (močvara), Bone Abbot abbey u boss zoni; ruševine/kripta | 2-7 |
| 6 | Wolfvale | L | regioni sa ciklusom | 12-13, šuma + močvarna nizija | Wolf King u najdubljoj zoni, Dire Den, močvarna zona (drowner/leech/toad), istraživanje | 2-9 |
| 7 | Stonebridge | L | tri pojasa između dve reke | 12-14 | dve reke, mostovi kao čuvane kapije; Bandit Lord hold (beži i vraća se); pećine na dalekim obalama, wyvern na liticama; Toll kapija (B7) | 3-10 |
| 8 | King's Rest | L | regioni po porodicama | 14-16 | svih 6 porodica, reka, dve boss zone: Bog Mother (močvara) i zmaj (planina); gilde Lv4 | 3-12 |

Primer (Troll Bridge):
```
static func template() -> Dictionary:
    return {
        "sizes": ["M"], "start": {"anchor": "edge"},
        "zones": [
            {"id": "start", "type": "start", "tier": 0, "biome": "meadow"},
            {"id": "near", "type": "wild", "tier": 1, "count": [2, 2], "biome": "meadow"},
            {"id": "bank", "type": "wild", "tier": 2, "count": [2, 3], "biome": "mountain"},
            {"id": "roost", "type": "wild", "tier": 2, "biome": "mountain", "anchor": "corner"},
        ],
        "links": [
            {"a": "start", "b": "near", "gate": "open"},
            {"a": "near", "b": "bank", "gate": "bridge", "guard": "first"},  # "Under the Bridge"
            {"a": "bank", "b": "roost", "gate": "guard"},
        ],
        "rules": {"river": {"between": ["near", "bank"], "edge_to_edge": true}},
        "must": [
            {"lair": "cave", "name": "Under the Bridge", "lair_level": 2, "at": "guarded_bridge"},
            {"lair": "cave", "enemies": ["cave_troll", "bandit", "bandit"], "zone": "bank"},
            {"lair": "cave", "enemies": ["bandit", "bandit_archer", "bandit"]},
            {"lair": "lair"}, {"lair": "wyvern_roost", "zone": "roost"},
        ],
    }
```

**Šta kampanja dobija:**
- Mapa se može ponovo igrati, a i dalje je „ta“ mapa (reka i trolovi su uvek na Troll Bridge-u).
- Bez rasipanja sadržaja na L: mape 6-8 dobijaju zone, čuvare i blago umesto 6 jazbina na
  ogromnom polju.
- Balans je stabilniji: budžet po zoni ograničava pritisak, pa je rasipanje između seed-ova
  manje (u BALANCE-CHANGES je SW bez izmena pao sa 3/4 na 1/4).
- Ista mašina pokreće random mape i kampanju, pa jedan test pokriva oba.
- Rizik: autoplay ciljevi kampanje (~95/80/70/50-60%) moraju da se izmere ponovo na šablonima.

---

## 7. Šta nam fali od sadržaja

| Stavka | Potreban art / koncept | Privremeno rešenje (bez novog arta) | Prioritet |
|---|---|---|---|
| Škrinja (mala, velika) | **da**, mala slika, 2 varijante | `LootBag` art ili prop-ovi crates/sacks | M3, visok |
| Svetilište | **da** (koncept: kamen sa svetlom, emisioni sloj) | pillar + candles + cairn set-piece | M3, visok |
| Ruševine / ulaz u kriptu | delom (prop-ovi ruins, crypt, tomb postoje) | set-piece od postojećih prop-ova + oznaka | M3 |
| Napuštena ispostava → ispostava | **da**, koncept u 2 stanja (ruina, obnovljena) | castle_l1 sa tamnim tintom (ružno, samo za test) | M5, visok |
| Barikada / zatvorena kapija | **da** | gatepost + fence + rock | M2 (samo `sealed`) |
| Kavez / zatvor | **da** | ironfence + skull set-piece | M8 |
| Neutralno selo | **da** (2-3 kolibe) ili set-piece | well, cart, haybale, fence, woodpile | M8 |
| Osmatračnica | opciono | guard_tower_l1 sa tintom ruševine | M3, nizak |
| Logor čuvara | ne | campfire, totem, skullpile, hide, crates | M2 |
| Elitna grupa (B10) | ne (veći sprite + ime) | — | M4 |
| Biomi terena: livada i šuma kao zone | ne (postoje) | — | M1 |
| Biom „reka/obala“ | ne (bankrock, reeds, mooring postoje) | — | M1 |
| Granice: šumski pojas, litice | ne | — | M1 |
| Boss stadijum IV ostalih staništa | **da** (PLAN: korisnik pravi koncepte) | stadijum III | kasnije |

Novi art ide po `docs/ART-STANDARD.md` (1 art piksel = 1 world px, senka gore levo, svetlo spreda
desno, bez podloge) i traži odobrenje korisnika pre zaključavanja stila.

---

## 8. Plan implementacije

Svaka faza je mala, ima svoj test i ne kvari postojeće mape: stari `generate(kit)` radi dok se
mapa ne prebaci, a `Session.random_settings.generator` bira `"classic"` ili `"zones"`.

| Faza | Šta | Fajlovi | Test / gotovo kad |
|---|---|---|---|
| **M0** alati | pregled zona u `LayoutPreview` (boja po tieru, granice, kapije, mesta); `--mapgen-batch=<šablon> --seeds=N --size=X` (samo generisanje i validatori, CSV statistika: vreme, retry, površine zona, budžet, broj prepreka); test determinizma (hash layout-a za fiksne seed-ove) | `layout_preview.gd`, `main.gd` (ili novi `tools/mapgen_batch.gd`) | batch radi na postojećem generatoru |
| **M1** graf i raspored | `ZoneGen`: razrešavanje šablona, raspored silom, Voronoi oblici, granice, kapije `open`, jazbine po biomu zone, staze od kapije; `MapLayout.zones/links`; biomi iz zona u terenu (`data.biome_regions`) | novo `scripts/mapgen/zone_gen.gd`, `zone_template.gd`, `templates/m_crossroads.gd`; `map_gen.gd` (pick_spot sa maskom zone), `map_layout.gd`, `terrain.gd` (_plan_biomes) | 100 seed-ova M bez greške; slike izgledaju kao regioni; autoplay radi kao i ranije |
| **M2** kapije i buđenje | `guard`, `bridge`, `ford`, `sealed` (samo nivo zamka); čuvari (monster „sentinel“ bez rađanja, bounty na logor); stanje zone dormant/awake/cleared; talasi samo iz budnih zona; rast po zoni | `monster.gd`, `kingdom.gd`, `main.gd` (spawn čuvara), `save_game.gd` (stanje zona) | autoplay: zona se budi tek posle kapije; pritisak fronta odgovara tabeli 4.3 |
| **M3** mesta | škrinja, svetilište, ruševine (B4 minimalno), osmatračnica; heroji ih biraju po ličnosti (pohlepni → škrinje), bounty na mesto; placeholder art | `building.gd` (kind „site“) ili novi `site.gd`, `hero.gd` (izbor cilja), `kingdom.gd` (nagrade), `config.gd` (`SITES`) | heroji otvaraju škrinje; zlato po tieru u ±15% |
| **M4** tierovi i budžeti | nivoi po tieru, budžet XP/zlata/pritiska, tabela težina (4.5), boss po veličini; metrike po zoni u autoplay ispisu | `zone_gen.gd`, `difficulty.gd`, `main.gd::_place_boss_lair` (boss zona), `config.gd` | autoplay: nivo heroja pri ulasku u zonu ≈ ulazni nivo tiera (±2) |
| **M5** ispostave | napuštena ispostava, claim (zamak Lv3), drugi grad: krug gradnje, ograničena lista zgrada, workeri, meta talasa, pad ≠ poraz | `kingdom.gd` (više gradova), `building.gd`, `hud.gd`/`selection_panel.gd`, `save_game.gd`, art | L mapa: autoplay osniva ispostavu i koristi je |
| **M6** šabloni S-XL | `s_star`, `m_crossroads`, `m_valley`, `l_regions`, `xl_realms` (+1-2 varijante po veličini), izbor šablona na ekranu random mape, ciklusi u regionima, `sealed` ključ (B5) za XL srce | `templates/*.gd`, `session.gd`, `scripts/ui/*` (random setup) | batch 50 seed-ova po šablonu bez greške; XL generisanje < ~5 s; XL autoplay test (4.6) |
| **M7** kampanja | 8 mapa → `template()` sa „must“ (tabela 6), veličine M/L; ponovni balans prema ciljevima | `scripts/maps/*.gd`, `map_gen.gd::generate_map` (bira template/generate) | autoplay 6 seed-ova po mapi; kriva monotona (~95/80/70/50-60%) |
| **M8** kasna igra | rivalska dvorana na kapiji (B7), kavez (B6), selo, lutajući boss/karavan (B3), elite (B10), uslov pobede B2 za XL | `scenario.gd` (B1-B3), ostalo po bloku | po bloku; samo uz dogovor (DESIGN-BACKLOG pravilo) |

### 8.1 Format podataka (predlog)
- Šabloni: GDScript `static func template() -> Dictionary` (isti stil kao `maps/*.gd`), uz
  validator šablona koji ime polja i vrednosti proverava pri učitavanju i ispisuje grešku.
- Katalog sadržaja: `Config.SITES`, `Config.GATES`, `Config.TIERS`, `Config.BIOMES` (biom →
  porodice jazbina sa težinama, recept granice, recept dekora), pored postojećih `LAIRS`/`ENEMIES`.
- `MapLayout` dodaci:
  - `zones: Array[Dictionary]` `{id, type, tier, biome, center, cells (PackedInt32Array na mreži 64), area, level_range}`
  - `links: Array[Dictionary]` `{a, b, gate, pos, dir, width, strength, road}`
  - `sites: Array[Dictionary]` `{kind, pos, zone, value, guard, data}`
  - `dens[*]["zone"]` i `data["biome_regions"]`, `data["gen"]`.
- Teren čita samo nove biome i nove vrste prepreka. Kapije i mesta crta igra kao zgrade/jedinice
  (logika odvojena od prikaza, CLAUDE.md).

### 8.2 Strategija testiranja
1. **Slike:** `--layout-png` sa zonama za svaki šablon i 5-10 seed-ova. Korisnik bira „ovo
   izgleda dobro“ pre M2.
2. **Batch provera:** 100 seed-ova po šablonu i veličini. Prolaznost svih validatora ≥ 99% posle
   retry-a, prosečan broj retry-ja i vreme generisanja (S/M < 1 s, L < 2 s, XL < 5 s).
3. **Determinizam:** isti seed → isti hash layout-a. Test se pokreće posle svake izmene
   generatora.
4. **Autoplay po zoni:** proširen izveštaj (vreme buđenja, otvaranja i čišćenja zone, pali
   heroji po zoni, nivo heroja pri ulasku naspram tiera, zlato iz blaga). Bot mora da stavlja
   bounty na čuvare i mesta.
5. **Dugi test XL:** headless na najvećoj brzini koju simulacija trpi. Prvo „skraćeni XL“ (isti
   šablon sa manjim budžetima i bržim tajmerima) za tok, pa 1-2 puna XL prolaza noću za
   stabilnost (memorija, autosave, streaming).
6. **Regresija kampanje:** posle M7 ista tabela kao u BALANCE-CHANGES (6 seed-ova po mapi).

### 8.3 Rizici

| Rizik | Uticaj | Ublažavanje |
|---|---|---|
| Classic AI šalje sva čudovišta na grad | zone bez smisla, XL nemoguć | dormant zone (M2) pre bilo čega drugog |
| Heroji sami odlutaju u T4 zonu i ginu | gubitak vrednih heroja | čuvari na kapijama; heroji procenjuju opasnost zone (tier naspram svog nivoa), slično Rogue bekstvu |
| Granice „cure“ (heroj ili kripovi prođu kroz šumu) | prolazi ne znače ništa | validator zatvorenosti na nav maski; granica od solida, ne od dekora |
| Performanse XL (prepreke granica) | sporo učitavanje, FPS | granice od retkih velikih solida + gust dekor; limit po veličini; streaming već postoji |
| Balans eksplodira (šabloni × veličine × težine) | beskonačno podešavanje | budžeti umesto ručnih brojki; metrike po zoni; mali broj šablona po veličini |
| Promena generatora kvari nastavak sačuvane partije | pogrešna mapa posle Load | verzija generatora u save-u; upozorenje |
| Art za nova mesta kasni | M3/M5 sa placeholder-ima | set-piece od postojećih prop-ova; art paralelno uz odobrenje |
| Obim (indie) | Faza 3 se rasplinjava | M8 tek uz dogovor po bloku; M1-M4 daju vrednost i bez ispostava |
| XP krivulja 11-20 nema dovoljno izvora | heroji stanu na Lv12 | budžet 4.2 + XP jazbine po nivou (predlog za balans) |

---

## 9. Primer: kako zona T2 postaje sadržaj

Zona `bank` (Troll Bridge, M, Normal, tier 2, mountain, površina ~1,5 M px²):
1. Nivo 3-7, ulazni nivo heroja 4, budžet XP ~2.200 (pola tiera, jer su dve zone T2).
2. Porodice iz bioma: `cave` 70%, `wyvern_roost` 30%. „Must“ traži jednu troll cave → postavlja se
   prva, najdalje od kapije.
3. Pritisak: cilj 0,4 × (5 heroja × snaga Lv4) → dve pećine `max_alive` 1, nivo 3-5, i jedna
   bandit pećina nivo 3-4.
4. Čuvar na mostu ka zoni: snaga ≈ 0,7 × pritisak zone → 3 bandita + 1 trol Lv4, stalni.
5. Blago: 2-3 male škrinje (120-300 g) iza jazbina, jedne ruševine (300-600 g + 150 XP) u uglu.
6. Dekor: stene i litice (recept mountain), scree i crag prop-ovi, granica prema reci je obala.

---

## 10. Veza sa gradivnim blokovima (DESIGN-BACKLOG)

| Blok | Uloga u generatoru |
|---|---|
| B1 Brojač vremena | meki tajmer buđenja zone, `sealed` kapija „dan N“ |
| B2 Ciljevi | uslov pobede po šablonu (bossovi + procenat jazbina) |
| B3 Okidači | kapija pala → zona budna; ključ predat → srce otvoreno; događaji kasne igre |
| B4 Mesto zadatka | ruševine, svetilište, selo |
| B5 Predmet i nošenje | ključ za tvrdu bravu (XL srce) |
| B6 Zatvor / kavez | sporedno mesto T2+ (oslobađa heroja) |
| B7 Rivalska dvorana | kapija tipa `toll` |
| B8 Faze bosa | boss zone |
| B9 Raspored talasa | talasi iz budnih zona, objavljeni po pravcu |
| B10 Elitni modifikator | čuvari i elite bez novog arta |

---

## 11. Otvorena pitanja za korisnika

**Privremeni odgovori (privremeno, čeka potvrdu korisnika), po njima se radi dok korisnik ne odluči:**
1. L/XL pobeda: svi bossovi + 80% jazbina.
2. Uspavane zone: da.
3. Zlato iz škrinje ide heroju, oporezovano (kao nagrada).
4. Ispostava se osvaja čišćenjem njene zone; sme kulu, kovačnicu, pijacu i krčmu, bez gildi.
5. Zmaj Lv30 samo na XL.
6. Nov art: ne pravi se i ne zaključava; placeholder od postojećih asset-a iza čiste veze
   (`site` kind → izgled), pa se art menja bez diranja logike.
7. XP jazbine raste sa nivoom čudovišta: da.
8. Šabloni: 2-3 po veličini.

Originalna pitanja:

1. **Uslov pobede na L/XL:** sve jazbine + bossovi (kao danas) ili bossovi + 80% jazbina?
2. **Uspavane zone:** da li u classic AI-ju jazbine van otključanih zona sme da čuvaju teritoriju
   i da ne napadaju grad? Bez toga zone ne rade.
3. **Škrinje:** zlato heroju (70/30) ili sve riznici? Može li heroj da nađe predmet (Faza 4)?
4. **Ispostava:** uslov zamak Lv3 (PLAN) i koje zgrade sme da ima (kula, krčma, pijaca, hram)?
   Da li je pad ispostave samo gubitak ili i kazna?
5. **Zmaj Lv30 na Extra Hard:** samo na XL ili na svakoj veličini?
6. **Art:** odobriti koncepte za škrinju, svetilište, napuštenu ispostavu, barikadu, kavez i selo
   (redosled: škrinja, svetilište, ispostava).
7. **XP jazbine po nivou čudovišta** (4.2): uključiti u sledeći krug balansa?
8. **Broj šablona:** za početak 1-2 po veličini, posle merenja više?

---

## 13. Družine na velikim mapama: predlog (čeka odobrenje korisnika)

Smer korisnika (2026-11-29): na L/XL se i dalje može podići ispostava, ali je srž velikih mapa da
se heroji okupe i zajedno izvrše daleki zadatak (jak boss, region za čišćenje). Igrač utiče samo
preko nagrada. **Nema formalne družine** (ni entiteta, ni UI-ja, ni posebne „pohod“ nagrade):
družinu čine heroji koji idu na istu nagradu, a svako sam igra svoju ulogu.

### 13.1 Šta već postoji u kodu
- **Isplata** (`kingdom.gd::on_killed`): `gold_reward + bounty` dobija samo heroj koji je zadao
  poslednji udarac. Healer (`support`) koji ga je lečio u poslednjih 20 s u krugu 450 px uzme
  `share` 25% iz njegovog novca (`_share_with_healers`). XP jazbine i bossa ide svima u krugu
  450 px, a XP običnog čudovišta samo ubici (healer pola).
- **Raspoređivanje:** `MAX_PURSUERS` (čudovište 2, zastava 2, jazbina 6), skor nagrade se deli
  sa `1 + others`, pa se heroji raspršuju umesto da se skupe.
- **Uloge danas:** healer stanje `SUPPORT` prati najbližeg heroja koji se bori (`follow_range`
  700 px), bilo koga, ne nužno onog na istoj nagradi; Ranger kituje (`_kite`, `kite_distance`) i
  bira najslabije čudovište; Warrior ima `shield_wall`; čudovišta biraju najbližeg heroja u aggro
  krugu (nema „privlačenja pažnje“).
- Nema okupljanja ni zajedničkog dolaska: heroji stižu jedan po jedan, brzinom svoje klase.

### 13.2 Deljenje nagrade (pravilo; ugrađuje ga agent za mehaniku)
Isplatu deljenih nagrada pravi agent za mehaniku (zajedno sa sistemom okidača/ciljeva). Ovde je
samo predlog pravila, da se ne radi dvaput:
1. **Učesnik:** u poslednjih **20 s** naneo štetu cilju (kod jazbine sa bossom važi i šteta bossu
   i pratnji) ili lečio heroja koji je naneo štetu; živ i u krugu **600 px** kad cilj padne.
2. **Podela:** preporuka **pola jednako, pola po doprinosu** (šteta; healer-u se računa izlečeno
   × 0,5). Alternativa: sve jednako. Monk i dalje daje svoj deo riznici; `_share_with_healers`
   tada otpada.
3. **XP** običnog čudovišta po istom pravilu (svako bar 50%); jazbina i boss kao danas.
4. **Bounty za čuvanje postoji samo za karavan** (odluka korisnika), nema opšteg pravila čuvanja.

### 13.3 Uloge na istoj nagradi (AI, bez novih entiteta)
„Saborci“ = heroji čiji je `goal` isti cilj (ili ista jazbina/boss).
- **Healer** (Priestess, Monk): kad ima saborce, prati i leči njih (prednost onima na istoj
  nagradi umesto najbližeg bilo kog), drži se iza borca, ne napada prvi.
- **Tenk** (Warrior, Knight, Berserker): ide prvi i staje između cilja i ranjivih saboraca.
  Čudovišta u izboru mete daju prednost heroju koji ih je poslednji udario (`last_attacker`,
  već postoji „hit back“) i tenku blizu sebe; Warrior `shield_wall` ostaje bonus.
- **Daljinski** (Ranger, Mage): drže `kite_distance` od cilja i ne ulaze prvi dok tenk nije u
  borbi, biraju metu koju tenk drži.
- **Rogue:** kao danas, gleda zlato; beži kad je 2+ čudovišta blizu, ali ne ako je tenk saborac
  na 150 px (oseća se sigurno).
- **Labavo zajedno:** heroj koji ide na daleku nagradu (više od ~1.500 px ili zona višeg tiera od
  njegovog nivoa) uspori ili sačeka na poslednjoj kapiji pred zonom cilja dok saborci ne
  stignu (najviše ~45 s), pa ulaze zajedno. Ličnost menja čekanje: Knight i Berserker kraće,
  Rogue i Mage duže, healer ne ulazi bez bar jednog borca.
- **Zajedničko povlačenje (opciono):** kad zbir HP-a saboraca padne ispod 40%, povlače se svi,
  ne jedan po jedan.

### 13.4 Šta generator obezbeđuje (radi se odmah)
- Daleki ciljevi visoke vrednosti: boss zone i regioni T3+ čija je snaga 3-4 heroja ulaznog
  nivoa (`zones[*].power`).
- Mesto okupljanja na sigurnoj strani svake kapije ka dubljem tieru (`links[*].rally`), koje
  koristi „labavo zajedno“.

Podela posla: deljenu isplatu (13.2) i okidače radi agent za mehaniku; uloge iz 13.3 (AI saradnje
na istom cilju) su predlog ovog plana, rade se tek posle odobrenja i posle deljene isplate.

---

## 14. Skrivene jazbine (2026-12-01)

Pravilo generatora (`zone_gen.gd`, `HIDDEN_*`), ne ručna zakrpa po mapi:
- Zona sa `"hidden": true`, ili must stavka sa `"hidden"`. Kampanja ga sama postavlja za svaku
  jazbinu koja je u `lair_states` mape `dormant` ili `sealed` (po tagu ili id-ju).
- Kapija ka skrivenoj zoni je najviše 150 px široka i bez puta (roads). Pojas oko zone je 1.35×
  deblji. Oko 400 px iza kapije stoji „paravan“ od tri šumska blob-a, pa staza skreće oko njega
  (izostaje ako bi zatvorio prolaz).
- Jazbina stoji na dalekom kraju zone (daleko od kapije i zamka, duboko u zaklonu).
- ZoneCheck: jazbina je bar 95% udaljenosti najdalje druge (ne-boss) jazbine. Od puta ka bilo
  kojoj drugoj jazbini je udaljena bar 480 px (heroji je ne nalaze usput).
- Izmene rasporeda (tagovi i id-jevi isti):
  - HH: Dire Den je u džepu u donjem desnom uglu (1.547 px; ostale dve jazbine 1.018 i 1.170 px).
  - Wolfvale: Drowned Fen je list-džep u jugoistočnom uglu, iza lowland zone. Na njegovom starom
    mestu je nova prazna močvarna zona `marsh`.
  - Spider Woods, Gallows, King's Rest: samo zaklon, raspored je već bio dalek.

## 12. Izvori

- VCMI, Random Map Template (format šablona): https://github.com/vcmi/vcmi/blob/develop/docs/modders/Random_Map_Template.md
- VCMI, RMG Description (algoritam): https://sources.debian.org/src/vcmi/1.6.5%2Bdfsg-2/docs/developers/RMG_Description.md
- HotA, Template Creation: New Features: https://h3hota.com/en/template-format
- HotA, šabloni: https://h3hota.com/en/templates
- Heroes wiki, Random Map: https://heroes.shoutwiki.com/wiki/Random_Map
- VCMI forum, H3 random map generator alternative (logika čuvara): https://forum.vcmi.eu/t/h3-random-map-generator-alternative/1124
- HoMM5 Jebus Cross na H5 generatoru (ograničenja H5 RMG): https://www.nexusmods.com/heroesofmightandmagicv/mods/35
- AoE II, Definitive Random Map Scripting Guide: https://forums.ageofempires.com/t/definitive-random-map-scripting-guide/104902
- AoE II RMS referenca (sekcije i atributi): https://docs.racket-lang.org/aoe2-rms/sections.html
- AoE II DE, RMS Features: https://www.forgottenempires.net/age-of-empires-ii-definitive-edition/rms-features
- Civilization, AssignStartingPlots (diskusija o plodnosti i startu): https://forums.civfanatics.com/threads/assignstartingplots-defaults-for-vp.662444/
- Dwarf Fortress wiki, Advanced world generation: https://dwarffortresswiki.org/index.php/DF2014:Advanced_world_generation
- Dwarf Fortress wiki, Biome: https://dwarffortresswiki.org/index.php/Biome
- RimWorld wiki, World generation: https://rimworldwiki.com/wiki/World_generation
- Boris the Brave, Dungeon Generation in Diablo 1: https://boristhebrave.com/2019/07/14/dungeon-generation-in-diablo-1
- Boris the Brave, Dungeon Generation in Unexplored: https://www.boristhebrave.com/2021/04/10/dungeon-generation-in-unexplored/
- Game Developer, Unexplored's secret: cyclic dungeon generation: https://gamedeveloper.com/design/unexplored-s-secret-cyclic-dungeon-generation-
- J. Dormans, Adventures in Level Design: Generating Missions and Spaces for Action Adventure Games (FDG 2010): https://pcgworkshop.com/archive/dormans2010adventures.pdf
- Dormans & Bakkes, Generating Missions and Spaces for Adaptable Play Experiences (IEEE TCIAIG 2011): https://research-portal.uu.nl/en/publications/generating-missions-and-spaces-for-adaptable-play-experiences/
- D. Kazemi, Spelunky Generator Lessons (put rešenja): https://tinysubversions.com/spelunkyGen/
- D. Kazemi, Spelunky Generator Lessons 2 (šabloni soba): https://tinysubversions.com/spelunkyGen2/
- M. Gumin, WaveFunctionCollapse: https://github.com/mxgmn/WaveFunctionCollapse
- K. Compton, So you want to build a generator: https://galaxykate0.tumblr.com/post/139774965871/so-you-want-to-build-a-generator
- Majesty: The Fantasy Kingdom Sim: https://en.wikipedia.org/wiki/Majesty:_The_Fantasy_Kingdom_Sim

Interno: [PLAN.md](PLAN.md), [DESIGN-BACKLOG.md](DESIGN-BACKLOG.md),
[BALANCE-AUDIT-2.md](BALANCE-AUDIT-2.md), [BALANCE-CHANGES.md](BALANCE-CHANGES.md).
