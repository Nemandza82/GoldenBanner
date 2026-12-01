# Plan i stanje rada (orkestracija agenata)

Ovaj fajl služi za nastavak posle prekida (npr. potrošen limit tokena): pročitaj ga, proveri stanje
fajlova i ponovo pokreni agente od mesta gde su stali. Ažurirati posle svake veće promene.

## Odluke korisnika (važe)
- Standard detalja: 1 art piksel = 1 world px, fiksni zum 1x (nema zumiranja, deo težine igre).
  Detalji u `docs/ART-STANDARD.md`, provera `tools/art/check_assets.py`.
- Teren: engine od tile-ova i objekata, gradi se u toku igre iz `MapLayout` (nasumične mape po seed-u).
- Nema kaldrme oko zamka: grad je utabana zemlja sa travom i uskim stazama.
- Putevi NE vode do jazbina (jazbine se otkrivaju istraživanjem).
- Senke padaju GORE LEVO (svetlo spreda desno) i moraju se jasno videti. Jedan sistem: `CastShadow`.
- Postojeći AI art (osvetljen odozgo levo) ostaje za sada; novi asseti "lit from the front-right";
  stari art uskladiti kad budemo radili jedinice po novom standardu.
- Prava svetla na zgradama su obavezna (emisioni sloj + PointLight2D + stalni sumrak).
- NEMA smene dana i noći (odluka 2026-11-29: nepotrebna komplikacija, igra ostaje „indie“ jednostavna).
- Mehanika, AI, UI/UX i generator mapa preneti iz `c:\Users\Nemanja\work\RobloxGames` (majesty_blox);
  grafika ostaje iz GoldenBanner.
- Panel izabranog objekta sa detaljima i akcijama; regrutovanje iz izabrane zgrade.
- Krug selekcije zgrade: ispod zgrade i oko podnožja (ne preko nje); kod jedinica ostaje ispod nogu.
- Otključavanje: Green Valley (zamak + Warriors' Guild) -> Howling Hills (+ Tavern/Rogue) ->
  Spider Woods (+ Blacksmith, nadogradnje Lv2) -> Troll Bridge (sve, Lv3); Skirmish = sve otključano.
- Klase u 3 nivoa (odluka korisnika, opcija A); kapacitet gilde po nivou gilde Lv1/2/3/4:
  - osnovne: Warrior, Rogue: 4/4/4/5;
  - srednje: Ranger, Monk, Priestess: 3/3/4/4;
  - jake: Berserker, Knight, Mage: 1/2/2/3.
  Nivo klase određuje i cenu i vreme regrutovanja (osnovne najjeftinije).
- Nadogradnje gilde: Lv2 ~1x cene gilde, Lv3 ~2x, Lv4 ~4-5x (veoma skupo, ~240 s, traži zamak Lv3);
  gilde jakih klasa ~1.5x skuplje po nivou.
- Imena heroja po klasi (svako ime ima uvek isti portret; data/hero_portraits.json):
  Warrior: Godric, Aldric, Edmund, Oswin, Wulfric, Harold, Leofric, Bertram, Cedric, Osric.
  Rogue: Rowan, Wystan, Garrick, Fenwick, Silas, Jory, Corwin, Tobias, Ashby, Dunstan.
  Ranger: Eadric Thorne, Brenna Hawke, Cyneric, Wren Ashwood, Aelwyn, Hereward, Elfled, Osbeorn.
  Priestess: Eleanor, Aldith, Edith, Hilda, Mildred, Rowena, Wynfled, Aethelburg.
  Monk (uvek muško): Brother Alcuin, Cuthbert, Aidan, Wilfrid, Oswald, Felix, Eadmer, Eanbald.
  Berserker: Hrolf Ironhide, Thorkel the Red, Sweyn Wolfmane, Ulf the Unbroken, Grimbold,
  Ketil Ashborn, Asgar Skullsplitter, Ragna Stormborn.
  Knight: Sir Aldhelm, Sir Geoffrey, Sir Baldwin, Sir Osmund, Sir Hugh of Ravenmoor,
  Sir Edwin the Steadfast, Dame Matilda, Sir Gerald Oakenshield.
  Mage: Eadwig Starcaller, Wystan Emberhand, Osgar Rimefrost, Aelfric Spellwright,
  Morcant Hollowmoon, Thurstan Cinderveil, Hildegard the Ashen, Ysolde of the Seven Lanterns.
- Izgled zgrada po nivoima: nivo 1 je uvek ustaljen, lep dizajn; nikad se ne pravi slabija/
  prostija verzija za niže nivoe. Novi nivoi se dodaju NAGORE (nov, veći vrh). Isto za koncepte:
  ako je stadijum I slab, kreće se od stadijuma II.
- Oblast za gradnju se širi: krug oko zamka + krug oko svake gotove zgrade (rastojanja se mere od
  podnožja zgrade, ne od slike).
- Početni heroji: NEMA ih nigde (i Green Valley je bez njih od 2026-11-29). Na ostalim mapama ih nema, niti
  ikakvih besplatnih heroja (izuzetno, uz poseban razlog mape i odobrenje korisnika); težina se podešava količinom i učestalošću neprijatelja, talasima,
  vremenom do prvog napada i početnim zlatom.
- Zgrade bez podloge (B1 skripta + AI dorada ivica; jazbina samo skripta), leže direktno na terenu,
  glavna masa gore levo. Nova krčma iz koncepta „Fearbane Buildings Tavern Asset Sheet“; stara krčma
  (preslikana, bez podloge) sačuvana kao alternativa u assets/buildings/alt/.
- Heroji moraju biti VREDNI (malo ih je, dragoceni su). Jedna gilda po vrsti; viši nivo zamka
  otključava drugu gildu iste vrste (skuplja). Gilda: nivo 1 = 4 heroja, nivoi 2-3 sposobnosti
  (bez novih mesta), nivo 4 = +1 heroj. Mesta ne smeju brzo da rastu.
- Prva mapa mora biti laka; težina raste po mapama. Balans: cilj autoplay pobeda ~95% / 80% / 70% / 50-60%.

## Agenti i podela fajlova
- Agent za teren: `scripts/world_map.gd`, `scripts/terrain.gd`, `scripts/cast_shadow.gd`,
  svetla (`scripts/building_lights.gd`), shaderi, `assets/map`, `assets/terrain`, `art/`, `tools/art/`,
  `docs/ART-STANDARD.md`.
- Agent za mehaniku: ostatak `scripts/` (main, hud, hero, unit, building, kingdom, config, map_gen,
  map_layout, maps/...).
- Agent za generator (Faza 3, od 2026-11-29): `scripts/mapgen/`, `tools/mapgen_batch.gd`,
  `scripts/zone_state.gd`, `scripts/treasure.gd`, `scripts/layout_preview.gd`, a u
  `scripts/maps/*.gd` SAMO raspored: `generate()`, `template()`, `layout_*` ključevi i imenovane
  tačke (markeri). Ciljevi, događaji i okidači u `info()` su agenta za mehaniku. Zajednički fajlovi
  (main, kingdom, monster, save_game, terrain): samo male izmene uz odmah parse proveru, i ne dok
  agent za mehaniku vrti batch.
- NAPOMENA (2026-11-29, agent za generator): mape kampanje se od sada prave iz
  `scripts/mapgen/campaign/<map id>.gd` (zone, markeri, tagovi jazbina; mape 1-2 fiksni seed, 3-8
  šabloni M/L). Stari `generate()` u `scripts/maps/*.gd` se više ne poziva dok postoji taj fajl.
  Batch rezultati kampanje od pre ove promene ne važe za nove rasporede.
- NAPOMENA (2026-11-29 ~20:40, agent za generator): u `main.gd` (bot, red sa `max_flags`) je
  ostao doslovni `
` u uslovu i igra nije mogla da se parsira; ispravljeno u jedan red, logika
  ista. Agent za mehaniku neka proveri da je to ono što je hteo.
- Minimapa (2026-11-29, agent za generator): `scripts/ui/minimap.gd`, gore desno u HUD-u
  (jedan red u `main.gd` posle HUD-a). Teren iz materijala terena, magla iz `Game.fog`, oznake
  5 puta u sekundi; klik/vučenje pomera kameru; karavan (grupe `caravans`/`caravan`) pulsira.
- QA agent: zaustavljen; ponovo ga pokrenuti kad teren i mehanika završe (samo prijavljuje, ne menja).
- Glavna sesija: koordinacija, `CLAUDE.md`, `docs/PLAN.md`.

## Limit tokena
- 2026-11-27 ~19:30: 5-časovni limit na 97%, resetuje se u 20:20. Zakazan automatski nastavak u
  20:24 (važi samo dok je ova Claude sesija otvorena). Ako se ne pokrene sam, napiši „nastavi“.
- 20:24: nastavljeno. Oba agenta su prekinuta limitom i ponovo pokrenuta. Korisnik je commit-ovao
  dotadašnji rad (d37bb9c). Svetla su priključena u building.gd.

## Stanje (2026-11-27)
- Teren: tile-ovi, prop-ovi, runtime engine, senke gore levo, uredan grad su gotovi.
  U toku: jače/vidljivije senke (provera u pravoj igri), zatim svetla (prototip na taverni,
  par slika pre/posle za korisnika, pa sve zgrade + uputstvo za priključivanje u building.gd).
- Mehanika: prenos gotov (ekonomija, gradnja, nadogradnje, magla rata, AI, UI panel, generator,
  4 mape, otključavanje, progres, skirmish, CastShadow priključen). U toku: balans (lakša prva mapa,
  rešiti limit od 4 heroja) i krug selekcije zgrada ispod zgrade.

## Stanje (2026-11-27, veče)
- Teren, senke i svetla su GOTOVI (agent za teren je završio).
- Mehanika i balans su GOTOVI (autoplay pobede: GV 8/8, HH 7/8, SW 6/8, TB 4/8).
- CLAUDE.md je ažuriran novom strukturom. QA agent radi (samo prijavljuje, izveštaj u scratchpad/qa2).
- Otvoreno pitanje: osnovni ugođaj Lighting daylight 0.7 (blagi sumrak) ili 0.5 (tamnije, jača svetla).

## Stanje (2026-11-28)
- Mehanika ZAVRŠENA: Roblox brzine, novi AI heroja (ličnost, odmor u zgradama, Rogue pije),
  talasi napada po mapi, veće mape kroz kampanju, QA lista, kamera van ivica.
  Balans: GV 6/6, HH 8/8, SW 6/8, TB 5/8. Otvoreno: retki pad pri gašenju, preklapanje zastavica nagrada.
- Svetla ZAVRŠENA (živi plamen, ugašena osnova, chunk-ovi terena).
- Zgrade bez podloge + nova krčma (235 px) su u igri; podaci po zgradi u assets/buildings/<kind>_meta.json.
  Napomena za build: .json fajlove dodati u include filter kad se napravi export_presets.cfg.
- GOTOVO: pravila gilda (jedna po vrsti, druga na zamku Lv3, nivo 4 = 5 mesta), nivoi heroja 1-10
  (skokovi na 3/5/7/9, ponos veterana), balans GV 8/8, HH 7/8, SW 6/8, TB 5/8.
- Sledeće: korisnik igra i daje utisak; po želji QA agent na celu igru.
- Čeka odluku korisnika: uvećanje zgrada; jedna gilda po vrsti sa kapacitetom 3/5/7 po nivou.

## Talas sadržaja (2026-11-28, u toku)
- Zgrade: Guard Tower, Marketplace, Rangers' Guild (3 nivoa izgleda), staništa Graveyard i Cave
  (3 nivoa); tools/art/tone_match.py usklađuje ton novih asseta sa glavnim konceptima.
- Jedinice: novi Rogue (charcoal), Ranger, kripovi bandit, cave_troll (pećina), skeleton, wraith (groblje).
- Mehanika: zastavica ne otkriva maglu, lista predmeta u kovačnici, oprema u panelu; logika kule,
  pijace, Rangera i novih kripova.
- Meni: glavni meni, kampanja kao mapa sveta (graf otključavanja: pređena mapa otvara 1-2 nove,
  sve otvorene se mogu ponovo igrati), ekran za random mapu (veličina S/M/L/XL, težina).
- Stari predlog dizajna je obrisan (2026-11-29); ideje koje vrede su u docs/DESIGN-BACKLOG.md.
- SLEDEĆE posle ovoga: „pro“ random generator po uzoru na HoMM3 (zone, čuvani prolazi i blaga,
  biomi, težine do Extra Hard sa bossom, npr. zmaj nivoa 20; treba art za bossove), biomi terena
  groblje/planina iz koncepata.

## Dizajn: odluke (ideje koje čekaju su u docs/DESIGN-BACKLOG.md)
- NIŠTA iz backlog-a se ne ubacuje dok se korisnik i glavna sesija ne dogovore stavku po stavku.
- Odobreno do sada: zamak otključava zgrade (dva sloja: kampanja „šta“, zamak „kada“), uloge
  neprijatelja kao podaci, vrednost heroja (plen po ličnosti, Rite of Return; hronika palih je
  uklonjena 2026-12-01, kartica rezultata umesto nje prikazuje najjačeg heroja mape),
  spasavanje na mapama 8 i 14 sme da oslobodi heroje (quest).
- Zamak ima 3 nivoa (kao StarCraft tier 1/2/3): Lv1 Keep (Warriors' Guild, Tavern, Guard Tower,
  Blacksmith), Lv2 Castle (Marketplace, Rangers' Guild, Monastery),
  Lv3 Stronghold (Wizard Tower, Knights' Hall, Berserker Lodge, druga gilda). Gilda Lv4 (+1 mesto) je skupa
  nadogradnja same gilde, ne zavisi od zamka. Nivo zgrade ≤ nivo zamka (Lv4 gilde izuzetak).
- Heroji: Outrider je IZBAČEN (preklapa se sa Rangerom); na njegovom mestu u konceptima je Rogue.
- Močvara: koliba iz „Fearbane Swamp Concept Compendium.png“ (Hut → Shrine → Lair → Brood Nest);
  boss stanište Bog Mother iz „Fearbane Swamp and Bog Mother’s Lair.png“. Staništa sa 4 stadijuma:
  I-III su nivoi staništa, IV je „boss“ verzija samo na boss mapama.
- Korisnik pravi nove koncepte (zgrade novih heroja, staništa wyverna/šume, staništa bossova): čekati.
- Worker (gradski NPC): zgrade se grade/nadograđuju SAMO radom workera (bez workera nema napretka;
  izmena korisnika 2026-11-30), više workera = brže, workeri se dele na sva gradilišta i popravke;
  zamak daje 2 + 1 po nivou; beže tek kad ih udare, ginu, zamak šalje novog.
  Brzina: build_time/upgrade_time u Config = vreme sa 1 workerom (WORK_RATE [1,0; 0,3; 0,15; 0,075]:
  2 workera = 1,3×, 3 = 1,45× brže; normalizovano 2026-11-30 bez promene ponašanja). Deljenje:
  gradilište sa najmanje workera, pa gradnja > nadogradnja > popravka, pa najbliže.
- Sporija gradnja (odobreno 2026-11-30), vreme sa 1 workerom: osnovne gilde (Warriors' Guild,
  Tavern, Rangers' Guild, Monastery) 35 s, jake (Knights' Hall, Wizard Tower, Berserker Lodge) 50 s,
  Guard Tower 20 s, Blacksmith i Marketplace 30 s. Nadogradnje, zamak i regrutacija bez promene.
- Oprema po klasi (korisnik 2026-12-01): svaka klasa kupuje svoju porodicu oružja i oklopa
  (Config: `GEAR_TIERS` brojke po nivou, iste za sve; `GEAR` imena po porodici; `HEROES[cls]["gear"]`
  bira porodice). Oružja: mač (Warrior), koplje (Knight), sekira (Berserker), bodež (Rogue), luk
  (Ranger), vatreni štap (Mage), sveti štap/buzdovan (Priestess), povezi/štap (Monk); oklopi: teški
  (Warrior, Knight, Berserker), laki (Rogue, Ranger), odora (Mage, Priestess, Monk). Priestess-in
  sveti štap NE povećava štetu nego lečenje (+8/16/26/40/60/85% po nivou, `heal` u GEAR_TIERS) i ona
  kupuje kad niko ne treba lečenje; Monk nema zlata, pa opremu u kovačnici dobija
  besplatno (odluka 2026-12-01; poruka „Monk equipped: ... (free)“).
- Cene (2026-12-01): Blacksmith 200 g, nadogradnja gilde Lv4 = 4.0x. Marketplace ostaje 200 g:
  povraćaj se meri od POSTAVLJANJA (ulaganje uključuje gradnju; odluka koordinatora). Lv1 daje
  +2 g/s, pa 200 g vrati za 30 s gradnje + 100 s prihoda = 130 s (porez na napitke nešto manje),
  što nije ispod granice od 120 s, dakle ne dominira. Bot ga ne meri: nikad ne podigne zamak na Lv2.
- Zgrade NE prikazuju „Lv N“ bedž (probano i uklonjeno 2026-11-30 po želji korisnika); nivo se vidi u
  panelu, heroji zadržavaju bedž.
- Save/Load: profili kampanje (Continue/New/Load) + „Save & Quit“ usred mape (jedan suspend slot
  po profilu i jedan za random mapu, briše se pri nastavku). Bez klasičnog save/load usred mape.
- Temple je spojen u Monastery (odluka korisnika 2026-11-30): Monastery (zamak Lv2) regrutuje i
  Monke i Priestesse; PRVA regrutovana klasa na mapi odlučuje, drugi red se uvredi i odlazi do
  kraja mape (poruka u igri, izbor se čuva u save-u). Pravilo exclusive_with više ništa ne koristi.
- Kampanjske mape: raspored se generiše po šablonu mape sa novim seed-om pri svakom startu.
- Bossovi čuvaju svoja staništa i moraju se naći i ubiti. Izuzetak: Bandit Lord na 50% HP beži u
  uporište i posle 90 s se vraća sa bandom u napad na grad (odluka korisnika: ostaje tako).
- Bossovi (koncept „Fearbane Creeps - Bone Abbot and Bog Mother.png“ postoji) čekaju svoj red u
  dogovoru oko predloga.
- Balans čeka.
- Družine (2026-11-29): nema formalne družine. Svaki bounty je zajednički: dele ga svi koji su
  učestvovali. Heroji na istom bountiju su družina i svako radi svoju ulogu (healer leči,
  tenk drži, strelci iz pozadine). Predlog pravila sprema agent za Fazu 3, pre ugradnje ide korisniku.
- Questovi na mapama (odobreno 2026-11-29, obavezno za kampanju, za random mape kasnije):
  - Događaji i okidači tokom mape (sistem okidač → uslov → akcija): drže tenziju i menjaju tok
    mape (npr. budi se zmaj, karavan stiže, most se ruši, iznenadni napad).
  - Raznovrsni glavni ciljevi mape pored „očisti sve“: ubij bossa, preživi N minuta, skupi zlato,
    isprati karavan. NE „odbrani selo“, NE „spasi zarobljenika“ kao glavni cilj (najslabiji,
    korisnik 2026-11-29); kao sporedni događaj (oslobođen heroj) sme samo uz dogovor.
  - Sporedni zadaci, lični questovi heroja i izbori: predloženi, čekaju dogovor.
  - Bounty „čuvaj“ postoji SAMO za karavan (korisnik 2026-11-29): heroji prate karavan i biju
    napadače dok ne izađe sa mape, nagrada se deli čuvarima. Nema čuvanja zgrada, workera ni
    heroja. Karavan: više prolaza (npr. 3, svakih 10-15 min), svaki put ga treba odbraniti.
- Standard na SVAKOJ mapi, bez obzira na cilj (korisnik 2026-11-29): brojač mira i odbrojavanje
  do sledećeg talasa u HUD-u, sinhronizovani talasi u stalnom ritmu (prvi ~2 min), bez curenja
  pojedinačnih kripova. Cilj mape igrač rešava POD pritiskom talasa; događaji idu povrh standarda.
- Talasi po jačini kripova (opšte pravilo, korisnik 2026-11-29): jači kripovi ulaze u talase
  kasnije, da heroji napreduju na slabijim. Svaki rang ima svoj ritam (hipoteza: slabi na 2 min,
  srednji na 6 min, najjači na 24 min); kad se tajmeri poklope, dolaze svi zajedno (veliki talas).
  Brojke se podešavaju u balansu, trol i wyvern ostaju jaki.
- Mape kampanje (odluka 2026-11-29): mape 1-2 fiksne (izabrani seed + ručne dorade), mape 3-8
  polu-random šabloni sa zonama koje menjaju mesto; srednje -> M, teške -> L. Ako generator nije
  stabilan: svaka mapa kampanje se dizajnira RUČNO (fiksno), ne ostaje na starim mapama.
- Dizajn kampanje: docs/CAMPAIGN-DESIGN.md, odgovori korisnika 2026-11-29:
  1. spašavanje kao opcioni sporedni događaj, oslobođeni heroj je besplatan: da;
  2. karavani: 3 ture / 12 min, poraz ako padnu 2, ruta od 2-3 varijante; karavan je SAMO na
     jednoj mapi (Troll Bridge) i ta mapa se temeljno testira;
  3. Wolf King NE napada grad za pun mesec (bossovi čuvaju stanište);
  4. priču nose kratke kartice i poruke, pripovedač Reeve Aldwin;
  5. Spider Woods -> Thornwood.
- Družine: zajednička isplata bountija (učesnik 20 s / 600 px, pola jednako pola po doprinosu) i
  saradnja uloga (MAPGEN-PLAN odeljak 13) ODOBRENE 2026-11-30.
- Monastery (spojen sa Temple): cena 220 / 250 / 450 / 675 ostaje (sredina stare dve, korisnik
  prepustio odluku 2026-11-30).

## Velike random mape i nivoi (odobren plan, 2026-11-29)
- Cilj: random L/XL mape za 15-20 h igre (po uzoru na HoMM3). Redosled faza: 1 -> 2 -> 3 -> 4.
- Faza 1: heroji nivoi 1-20 (struktura D&D 5e), protivnici 1-30. Važi i za kampanju.
  Snaga: heroj Lv20 ≈ 15-20 heroja Lv1 u direktnoj borbi (Lanchester), praktično nepobediv za roj
  slabih (AoE, oklop, izbegavanje); veliki skokovi na 5/11/17. Čudovište nivoa M ≈ heroj nivoa M.
  KORISNIK JOŠ ISTRAŽUJE progresiju snage: brojke se zaključavaju tek posle njegovog odgovora.
- Faza 2: tehnika za ogromne mape (L ~9600x5400, XL ~14400x8100): streaming terena/objekata/
  magle po delovima, usporena simulacija dalekih delova, autosave.
- Faza 3: generator po zonama (HoMM3 šabloni): zone po težini, čuvani prolazi, blago/artefakti,
  bossovi Lv25-30, zmaj Lv30 na Extra Hard. Ispostave/drugi grad: kad grad dostigne Lv3, može se
  osnovati još jedan grad.
- Faza 4: predmeti do Lv20, Knight/Berserker/Monk, biomi kao zone.

## Demo kampanja: 8 mapa (odobreno 2026-11-29)
| # | Mapa | Težina | Veličina | Novo | Neprijatelji | Zamak |
|---|---|---|---|---|---|---|
| 1 | Green Valley | lako | S | osnovna petlja (guild, tavern, blacksmith, tower, radnici, zastavice) | vukovi | Lv1 |
| 2 | Howling Hills | lako | M | zamak Lv2, Marketplace, Rangers' Guild, talasi | Dire Wolf | Lv2 |
| 3 | Spider Woods | srednje | M | Priestess (u Monastery-ju) | Wild Boar, Sacred Grove | Lv2 |
| 4 | Troll Bridge | srednje | M | reka/mostovi, kule, zamak Lv3, druga gilda | Cave Troll, banditi | Lv3 |
| 5 | Gallows Hill | srednje | M | Wizard Tower, Mage | Skeleton, Ghoul, Wraith | Lv3 |
| 6 | Wolfvale | teško | L | prvi boss, istraživanje | Wolf King, Dire Wolf | Lv3 |
| 7 | Stonebridge | teško | L | boss koji beži i vraća se | Bandit Lord, trolovi, banditi | Lv3 |
| 8 | King's Rest | teško | L | finale, sve otključano, gilde Lv4 | sve porodice + oba bossa | Lv3 |
- Graf: 1 → 2 → [3 | 4] → 5 (traži 3 i 4) → [6 | 7] → 8 (traži 6 i 7). Kampanja nema XL.
- Pravilo: sav sadržaj (svi heroji, neprijatelji, bossovi) mora se pojaviti kroz kampanju; lake mape
  uvode heroje, na teškim su svi. Raspored (odobren):
  | # | Mapa | Novi heroji | Neprijatelji | Boss |
  |---|---|---|---|---|
  | 1 | Green Valley | Warrior, Rogue | Wolf | - |
  | 2 | Howling Hills | Ranger, Monk | Dire Wolf, Wild Boar | - |
  | 3 | Spider Woods | Priestess (Monastery: prvi regrutovani red ostaje) | Forest Spirit, Bandit, Bandit Archer | - |
  | 4 | Troll Bridge | Berserker | Cave Troll, Wyvern | - |
  | 5 | Gallows Hill | Mage, Knight | Skeleton, Ghoul, Wraith, Bog Hag | Bone Abbot (mini) |
  | 6 | Wolfvale | svi | šuma + močvara (Drowner, Leech, Toad) | Wolf King |
  | 7 | Stonebridge | svi | pećine + Wyvern | Bandit Lord |
  | 8 | King's Rest | svi | sve porodice | Bog Mother + Three-Headed Dragon |
- Veličine kao random (S 2752×1536, M 4800×2700, L 9600×5400); L tek posle Faze 2, do tada najveća koja radi.
- Kasnije: mapa sveta se širi ekspanzijama (novi regioni se otključavaju).

## Balans (odluke po BALANCE-AUDIT-2, 2026-11-29)
- Bossovi su OBAVEZNI za pobedu (sve jazbine + boss), nivo prema težini mape, razumna nagrada.
- Pijaca: samo JEDNA po gradu (nadogradnja povećava prihod i robu); druga tek uz ispostavu.
- Kule: rastuća cena za svaku sledeću (+50%); domet kule ne sme da dohvati jazbinu.
- Gilda Lv4: +1 mesto I nešto jako (najjača sposobnost klase / bonus herojima gilde).
- Odvod zlata za heroje: oprema u 5-6 nivoa sa nelinearnim cenama (prati nivoe 1-20), potrošna
  roba (napici, svitci), usluge (blagoslov, trening, gozba); porez vraća deo kraljevstvu.

## Saradnja heroja na istoj nagradi (odobreno 2026-11-30, MAPGEN-PLAN 13.3)
- Bez formalne družine: „saborci“ su heroji sa istim ciljem (bounty). Uloge (Config.HERO_ROLE):
  healer (Priestess) leči i prati prvo saborce na nagradi, drži se iza; tenk (Warrior, Knight,
  Berserker) ide prvi, čuvari jazbina/bossovi ga radije napadaju; daljinski (Ranger, Mage) i Rogue
  čekaju da tenk uđe prvi; Rogue ne beži od gužve dok je tenk saborac blizu.
- Daleka/opasna meta (jazbina 1.500+ px od zamka, boss): saborci se okupe na tački ~650 px pre
  mete i kreću zajedno (najmanje 8 s, najviše 45 s × ličnost klase). Povlače se zajedno kad
  zbir HP-a saboraca padne ispod 40%. Brojevi u Config.COOP.
- Monk (uloga „support“, odluka 2026-11-30): brani grad; kad u gradu nema posla, ide sa družinom
  na nagradi (2+ heroja na istoj nagradi ili jedan ka dalekoj/opasnoj meti) kao borac uz njih, aura
  ih leči. Zlato i dalje ne uzima (ide u riznicu), XP normalno. Za vreme napada, ako je do 900 px
  od zamka, ostaje da brani.

## Ciljevi na jednom mestu (2026-12-01)
- Random (zone) mape dobijaju prave ciljeve od generatora (ZoneGen.random_objectives): S/M „Destroy
  the lairs n/N“, L/XL „Destroy most lairs n/ceil(80%)“ + „Slay the bosses n/m“. Pobeda ide samo
  kroz ciljeve (Scenario) na svakoj mapi; stari victory_lair_share je uklonjen.
- Linija na sredini vrha = samo ime mape. Brojač „found“ je na redu cilja za uništenje jazbina
  („Destroy the lairs 3/7 · 5 found“); kod drugih ciljeva nema brojača jazbina.
- Uvodni toast, intro i kartica rezultata uzimaju tekst ciljeva iz Scenario-ja (jedan izvor); info
  „objective“ ostaje samo za karticu na mapi sveta (check_maps ga proverava).

## Bossovi bez nivoa (odobreno 2026-12-01)
- PRAVILO: sve se balansira za KAMPANJU; random mape samo izvode vrednosti iz kampanjskih po jednom
  dokumentovanom pravilu, nikad zasebno. Bot runde ne menjaju igru, daju predloge.
- PRAVILO: procenat pobeda nije dovoljan. Svaki bot izveštaj daje i PALE HEROJE po partiji
  (min/prosek/max) pored pobeda, uz oznaku „prelako“ kad se pobeđuje sa ~0 palih (korisnik je mapu
  sa 4 pala heroja ocenio kao „baš super“).
- Jedinstveni bossovi nemaju nivo: brojke u Config ENEMIES su kampanjske (Wolf Queen 1100/16,
  Wolf King 3200/30 oklop 2 + vukovi Lv5, Bandit Lord 3200/30 (skriven se leči do 75%), Bone Abbot
  1800/22, Bog Mother 3400/22 oklop 3, zmaj 7000/34 oklop 4). XP po bossu je fiksan, dozvani imaju
  fiksan nivo.
- Random mape: blok po veličini se RAČUNA (Config.boss_block): HP i XP × (snaga očekivane družine
  te veličine / družine iz kampanje), šteta × (HP tenka / tenka iz kampanje); boss samo na svojim
  veličinama (Wolf Queen/King S-M, Lord/Abbot/Bog Mother M-L, zmaj L-XL); težina množi HP
  (0,75-1,6) i štetu (0,85-1,3) odvojeno.
- Predlog (nije urađeno): generator tabela talasa za random mape da se oslanja na kampanjske tabele
  (broj jedinica i nivoi u sličnom trenutku), po istom pravilu.

## Audit koda (2026-12-01, docs/CODE-AUDIT.md)
- main.gd je podeljen: razvojni deo je u scripts/dev/ (cli_args, autoplay_bot, probes, power_sim),
  main.gd zadržava pokretanje mape, kameru, unos i postavljanje zgrada.
- Spojeno na jedno mesto: ivica magle (Game.frontier_points), imenovanje jazbina (LairSelector),
  brzina grupe i pravljenje raider-a, Kingdom.save_state/load_state, NAV_CELL (Config), tema HUD-a
  (UiTheme.make_hud), format vremena m:ss (Config.mmss).
- Ispravljeno: pauza talasa (karavan) preživi Save & Quit; _bounty_score i _find_bounty računaju
  istu sklonost (karavani); --probe-waves uklonjen (zamena: --wave-timeline); Begin u UI testovima
  više ne pokreće igru dvaput; jedan fallback početnog zlata; direktan start bez Session-a ne
  upisuje napredak.
- Performanse: razmicanje jedinica preko prostorne mreže (bilo n²), raid_active jednom po frejmu.
- Obrisano: sav sigurno mrtav kod iz audita, klasični generator i stara raids logika (privremeni
  generator talasa više nije potreban: sve mape imaju tabele).

## Tabele talasa (odluka korisnika 2026-11-30; zamenjuje tier-ove, okupljanje i rast jazbina)
- Jazbine NEMAJU stražu: zgrada sa HP-om koja između talasa ništa ne rađa. Nema više rasta jazbina
  (den growth), spawn_interval/max_alive straže, okupljanja (WAVE_DEN_SHARE), tier tajmera ni
  kind_after. Bossovi i njihove jazbine ostaju kakvi su bili.
- Talasi dolaze iz tabele u `info()` mape (`"waves"`; format i pravila: docs/WAVE-TABLES.md): za
  svaki talas i svaku jazbinu [vrsta, broj, nivo]. Ključ je id jazbine, tag (sve jazbine sa tim
  tagom) ili marker. Posle kraja liste ponavlja se poslednji red, +1 nivo na 2 ponavljanja.
  `after_wake` za uspavane/zapečaćene jazbine; termin u pauzi (karavan) ne troši red; red može
  imati `say` (baner).
- Usklađen dolazak ostaje: sve grupe talasa stižu zajedno, sat u HUD-u pokazuje dolazak.
- Srušena jazbina odmah pušta svoju grupu NAREDNOG talasa (iz tabele) ka gradu i više ne
  učestvuje. Panel jazbine pokazuje „Next wave from here: …“.
- Sve mape kampanje imaju tabele (GV po zadatoj tabeli, 2-8 po nacrtima dizajnera). Random mape
  za sada koriste PRIVREMENI generator (WaveTable._fallback_group) dok agent za random mape ne
  napravi generator tabela.
- Uklonjeni dupli događaji: HH noćni čopor, GH Night of the Dead i utvare na 6 min, WV raid_now
  punog meseca, Thornwood pljačka. Baneri su prebačeni na redove tabele. KR „swamp boils“ i 33%
  zmaja sada samo pomeraju sledeći talas ranije (`next_wave_now`).

## Talasi i težina (pravila korisnika, 2026-11-29 veče)
- UČESTALOST TALASA JE PRAVILO ZABAVE, NE POLUGA BALANSA. Talasi moraju da dolaze dovoljno često
  da igra bude zanimljiva: rana akcija, stalan ritam, nikad dugi mrtvi periodi. Talasi se NIKAD
  ne proređuju niti pomeraju kasnije radi težine. Težina se podešava drugim polugama: snaga talasa
  (veličina, sastav, tier, nivo), statovi heroja i kripova, cene (zgrade, regrutacija, oprema,
  usluge) i ekonomija (prihod, cena bounty-ja).
- Ritam (sve mape, fiksna mreža od starta mape): slabi od 2:00 na 2 min, srednji od 8:00 na 6 min,
  jaki (trol, wyvern) od 20:00 na 12 min; na 20, 32, 44 min sva tri se spajaju u veliki talas.
  Najava 12 s. (Probana mreža od 1 min 2026-11-30: korisniku prečesto, vraćeno na 2 min.) Karavani su DODATNA napetost, ne pauza (najviše ~60 s
  zatišja dok karavan kreće).
- Tierovi kripova (Config.CREEP_TIER / RAID_TIERS): jači kripovi ulaze u talase kasnije, da heroji
  prvo napreduju na slabijima. Svaki tier ima svoj tajmer: slabi (vukovi, banditi, kosturi...)
  prema mapi (`raids.first/interval`), srednji (strašni vuk, vepar, davitelj, krastača), jaki
  (trol, wyvern); elitni/bossovi nikad u talasima po tajmeru (samo događaji). Tajmeri koji se
  poklope (u roku od 30 s) spajaju se u jedan veliki
  talas sa jačim upozorenjem. Jazbine jakih kripova drže svoje kod kuće (čuvaju jazbinu) dok
  njihov tier ne krene. Mapa može da menja sve preko `raids.tiers`.
- Usklađen dolazak (odobreno 2026-11-30): u talasu svaka grupa kreće tako da sve stignu do grada
  zajedno (putanja / brzina najsporijeg; najdalja kreće na vreme talasa, bliže kasnije). Grupe koje
  čekaju ostaju kod kuće kao obični čuvari; dodatni napadači se pojave tek pri polasku. Grupa ispred
  plana malo uspori; kašnjenja (borbe) se ne nadoknađuju. Sat u HUD-u i najava 12 s pokazuju DOLAZAK.
  Burst iz srušene jazbine ne učestvuje (ide odmah). Izmereno: raspon dolaska 0-4 s (GV, TB, WV).
- Rast talasa na M/L (po Q5, odobreno 2026-11-30): growth TB/GH/WV/SB/KR 1,0, Thornwood 0,75;
  level_growth TB/KR/WV 0,25, GH/SB 0,3; size_cap Thornwood/TB 11, GH/WV/SB 12, KR 13. Početno zlato
  mapa 3-8 +200. XP za explore zastavicu 30 (ostali heroji ne dobijaju XP za maglu, samo Ranger).
- Veličina talasa: `raids.min` (prvi talas, uključujući okupljene iz jazbina; ostatak dopune
  dodatni napadači raspoređeni po više jazbina, pa talas dolazi sa više strana) + `growth` po
  slabom talasu, do `size_cap`. Srednje mape: prvi talas 5, +1,5 po talasu.
- Trol i wyvern ostaju jaki (Report 2: trol 300/18, oklop 3, regen 5; wyvern 220/16); dozvoljeno
  je ±10% ako krivulja to traži.
- Karavan otkriva maglu oko sebe kao heroj (CARAVAN_SIGHT 220), grupa „caravans“ (za minimapu).

## Faza 2 i 3 (2026-11-29)
- Faza 2 (velike mape) GOTOVA: streaming terena i objekata, magla, uspavljivanje dalekih čudovišta,
  autosave na 3 min (ostaje kao zaštita od pada, iako omogućava ponovno učitavanje), Shift/ivica za
  kameru. U toku: ekran za učitavanje sa trakom napretka.
- Faza 3 (generator sadržaja po zonama) je SLEDEĆA VELIKA FAZA i okosnica random mapa; i mape
  kampanje postaju nasumične po šablonima sa ograničenjima „šta mora“. Kampanja prelazi na
  M (srednje) i L (teške) tek uz generator. Istraživanje i plan: docs/MAPGEN-PLAN.md.
- Faza 3 stanje (2026-11-29 veče): M0, M1, M6 gotovi (XL prolazi), M2/M3/M4 delom; kampanja
  (raspored) na zonama: mape 1-2 fiksne, 3-5 M, 6-8 L, ugovor tagova i markera za događaje u
  MAPGEN-PLAN.md. Balans random M/L/XL još nije fer za bota (detalji na vrhu MAPGEN-PLAN.md).
- Faza 3 stanje (ranije): M0 i M1 gotovi, M2/M3/M4/M6 delom.
  Random mapa uvek ide kroz generator zona (i iz menija i uz `--skirmish`); klasični generator
  i opcija „Classic“ su uklonjeni (odluka korisnika 2026-12-01).
  Privremeni odgovori na 8 pitanja Faze 3 i predlog družina: MAPGEN-PLAN.md, odeljci 11 i 13.

## Logika kripova
- Podrazumevano je vraćena STARA logika (Config.MONSTER_AI = "classic", 2026-11-29): sa novom
  („natural“) kripovi čuvaju teritoriju i grad napadaju samo talasi, pa su lake mape bile previše
  mirne. Nova se revidira polako (predlog: češći talasi + mali izleti iz jazbina); za probu
  `--monster-ai=natural`.

## Na čekanju (posle commit-a korisnika)
- Prirodnija logika izbora mete za kripove: teritorija (leash) oko jazbine, uzvraćanje napadaču,
  lepljiva meta, ličnost po vrsti (vuk bira ranjene, bandit heroje sa zlatom/radnike, trol zgrade
  i kule, utvara heroje bez magije), talasi drže jedan cilj. Prioritet: heroj > ZGRADA > radnik.
  Pokrenuti tek kad svi agenti završe i korisnik commit-uje.
- Čišćenje git istorije (filter-repo + force push, uz potvrdu korisnika).

## Sledeći koraci
1. Završiti senke i svetla (teren), priključiti svetla u building.gd (mehanika).
2. Završiti balans sve 4 mape, tabela pre/posle.
3. Ažurirati `CLAUDE.md` novom strukturom (glavna sesija).
4. Pokrenuti QA agenta na celu igru, rešiti prijavljene probleme.
5. Kasnije (odluke korisnika): mapa sveta za izbor/ponavljanje mapa, izgled zgrade u izgradnji
   (skele/temelj, treba art). Nema minimape ni skoka na jazbinu: jazbine se nalaze istraživanjem
   sa zastavicama, i na prvoj mapi.
6. Kasnije: jedinice po novom standardu (i svetlo spreda desno), novi neprijatelji (goblin, pauk, trol,
   šaman), zgrade (Guard Tower, Marketplace, Ranger Lodge...).
