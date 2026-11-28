# Predlog: revizija i proširenje gameplay dizajna

Status: PREDLOG (2026-11-28, druga verzija posle korisnikovih komentara). Ništa iz ovog fajla
nije urađeno u kodu. Polazište je ono što igra već ima (`scripts/config.gd`, `kingdom.gd`, `hero.gd`,
`monster.gd`, `building.gd`, `scripts/maps/*.gd`) i odluke iz `docs/PLAN.md`. Svaka stavka ima oblik
**sada -> predlog -> zašto -> kako u kodu**, tako da se može odobriti ili odbiti zasebno. Imena iz
drugih igara služe samo kao referenca. U naš dizajn ne prenosimo nijedno ime ni sadržaj.

**Oznake statusa:**
- **[odobreno]**: korisnik je odobrio. Implementacija može da krene.
- **[u diskusiji]**: korisnik još razmišlja. Ne implementirati.
- **[predlog]**: novo u ovoj verziji, čeka odluku.
- **[u radu]**: već postoji u radnoj kopiji (nekomitovano): `guild_ranger` + Ranger, `guard_tower`,
  `marketplace` + `POTIONS`, `Config.LAIRS` (lair, cave, graveyard) sa `lair_level` 1-3, i neprijatelji
  `bandit`, `cave_troll`, `skeleton` i `wraith` (placeholder art). Predlog se oslanja na te vrednosti.

---

## 0. Sažetak na jednoj strani

**Šta zadržavamo:** indirektnu kontrolu (nagrade, zastavice za istraživanje), heroje sa ličnošću
(greed/retreat/rest_until), malo dragocenih heroja (jedna gilda po vrsti, 4 mesta), dve progresije
(nivo gilde daje sposobnosti klasi, a nivo heroja lične osobine na 3/5/7/9), vremena regrutovanja i
nadogradnje, jazbine skrivene u magli, talase napada i autoplay balans.

**Šta je novo u ovoj verziji:**
1. **Kampanja od 20 mapa u 3 nivoa težine** (Beginner 5, Advanced 8, Expert 7) **[predlog]**.
   Svaka mapa uvodi jednu novu stvar za igrača, jednu novu pretnju i jedan **obrazac cilja** (relikvije,
   spasavanje, ekonomski cilj, rivalsko naselje, bos u fazama, raspored talasa, ekspedicija...).
   Svi obrasci su naše verzije. Mapa sveta se grana, ali red ostaje fiksan (odeljak 1).
2. **20 mapa su uglavnom podaci.** Predlažem 8 gradivnih blokova koji se ponovo koriste (kalendar
   dana, ciljevi i faze, okidači, mesta zadataka, predmeti koje heroji nose, zatvor, rivalska dvorana,
   faze bosa) u novom `scripts/scenario.gd`. Mapa je onda samo `info()` sa listama (odeljak 1.5).
3. **Plen palih heroja [odobreno]:** kesa (zlato, predmeti, deo vrednosti opreme) ostaje na zemlji.
   Ko će je uzeti zavisi od ličnosti: Rogue uvek, Knight nikad, a Priestess je vraća riznici (odeljak 3E).
4. **Revizija rostera [predlog]:** 8 klasa heroja i 5 porodica neprijatelja sa jasnim ulogama, uz
   matricu kontri. Outrider, Elf i Dwarf se spajaju ili izbacuju, a Paladin ulazi u Knight-a. Popunjene
   su rupe: neprijatelj koji kažnjava strelce (Skeleton sa štitom), magijska otpornost (Cave Troll)
   i protivnik krađe (Monk) (odeljak 5).
5. **Ostaje kako je odobreno:** zamak otključava zgrade u dva sloja **[odobreno]**, uloge neprijatelja
   kao podaci **[odobreno]**, vrednost heroja (hronika palih, plen, Rite of Return) **[odobreno]**.
   Model stata (armor, evasion) je **[u diskusiji]**.

**Prvi talas rada (bez novog arta):** čišćenje talasa, zamak otključava zgrade, roster heroja i
hronika palih, plen palih heroja, pa kalendar i motor ciljeva. Posle toga se 4 postojeće mape
prebacuju na nove podatke (odeljak 10).

---

## 1. Kampanja: 20 mapa **[predlog]**

### 1.1 Sada
| # | Mapa | Zgrade | Max nivo | Neprijatelji (stvarno) | Zlato | Cilj |
|---|---|---|---|---|---|---|
| 1 | Green Valley | guild_warrior | 1 | wolf | 350 | uništi jazbine |
| 2 | Howling Hills | + tavern | 1 | wolf | 480 | uništi jazbine |
| 3 | Spider Woods | + blacksmith | 2 | wolf (fallback) | 520 | uništi jazbine |
| 4 | Troll Bridge | isto | 4 | wolf (fallback) | 700 | uništi jazbine |

Sve 4 mape imaju isti cilj (`Config.OBJECTIVE`, pobeda u `kingdom.gd::_process` kad je
`dens_left() == 0`). Talasi su uvek vukovi.

### 1.2 Principi
1. **Jedna ponuda + jedna pretnja + jedan obrazac cilja po mapi.** Nova stvar za igrača je odgovor
   na novu pretnju. Tako StarCraft II gradi kampanju oko nove jedinice po misiji, a Kingdom Rush
   uvodi neprijatelje retko i zatim ih ponavlja.
2. **Tri nivoa težine** (žanrovska struktura: početni nivo uči sisteme jedan po jedan, srednji
   uvodi rivale, vremenske rokove i ciljeve u više faza, ekspertski velike bosove, preživljavanje
   i posebne uslove pobede). Naši nivoi: **Beginner „The Valley Kingdom“** (1-5),
   **Advanced „The Wider Realm“** (6-13) i **Expert „The Long Night“** (14-20).
3. **Uslovi pobede se razlikuju.** Od mape 5 skoro svaka mapa ima drugi uslov ili dve alternativne
   pobede (Northgard pokazuje da više puteva do pobede menja odluke tokom partije).
4. **Vrednost heroja ostaje u centru:** nema besplatnih heroja osim tamo gde mapa ima jasan razlog
   (spasavanje zarobljenika, mape 8 i 14). Ta dva slučaja traže odobrenje korisnika (pravilo iz PLAN.md).
5. **Imena:** naša sa mape sveta (Green Valley, Howling Hills, Blackwood, Riverford, Wolfvale,
   Whitburg, Stonebridge, King's Rest, Troll Bridge) i nova originalna imena.

### 1.3 Tabela mapa A: šta svaka mapa uvodi
Veličine: S 2400×1344 (sada GV), M 2752×1536, L 3104×1760, XL 3488×1952 (sada TB), XXL 4000×2240.

| # | Mapa | Nivo | Novo za igrača | Nova pretnja | Max zamak | Veličina |
|---|---|---|---|---|---|---|
| 1 | Green Valley | Beginner | Warriors' Guild, Warrior, zastavice, nagrade | Wolf | 1 | S |
| 2 | Howling Hills | Beginner | Tavern, Rogue | Dire Wolf, talasi napada | 1 | M |
| 3 | Blackwood (ex Spider Woods) | Beginner | nadogradnja zamka -> Blacksmith | Wild Boar (oklop, juriš) | 2 | M |
| 4 | Troll Bridge | Beginner | Guard Tower | Cave Troll (ruši zgrade) | 2 | L |
| 5 | Riverford | Beginner | Marketplace, napici, **kalendar dana**, plen | Bandit (krade zlato) | 2 | M |
| 6 | Wolfvale | Advanced | Rangers' Guild, Ranger, **relikvije** | Forest Spirit; boss **Wolf King** | 2 | L |
| 7 | Whitburg | Advanced | zamak Lv3, druga gilda | Bandit Archer, **rivalsko naselje** | 3 | L |
| 8 | King's Rest | Advanced | Temple, Priestess (otključava se spasavanjem) | Skeleton (štit), **noć** | 3 | M |
| 9 | Greyfell | Advanced | **Golden Banner** (zastava okupljanja) | Wyvern (leti), raspored talasa | 3 | L |
| 10 | Gallows Hill | Advanced | Temple Lv2 (Rite of Return), **nošenje predmeta** | Ghoul (roj, krade život) | 3 | M |
| 11 | Ravenscar Abbey | Advanced | Wizard Tower, Mage | Wraith; boss **Bone Abbot** (skriven) | 3 | L |
| 12 | Stonebridge | Advanced | zamak Lv4, gilde Lv4 | boss **Bandit Lord** (napada, beži, vraća se) | 4 | XL |
| 13 | Highmoor | Advanced | Knights' Hall, Knight | opsadni logori, **rok** | 4 | XL |
| 14 | Blackwater Fen | Expert | Berserker Lodge, Berserker (spasavanje) | Drowner, Bog Hag | 4 | L |
| 15 | Thornmere | Expert | Wizard Tower Lv3 (Frost Nova) | Giant Leech, Toad; boss **Bog Mother** | 4 | L |
| 16 | Emberpeak | Expert | - (savladavanje) | gnezda koja legu **Elder Wyvern** | 4 | L |
| 17 | Hollow March | Expert | Monastery, Monk | horda: 10 lair-ova, napad odmah | 4 | XL |
| 18 | Shardfell | Expert | - (ekspedicija) | 7 čuvara (elitne verzije) | 4 | XXL |
| 19 | Dragon's Maw | Expert | Sunforged Spear (relikvija sa mape 18) | boss **Three-Headed Dragon** | 4 | XL |
| 20 | The Last Banner | Expert | - (finale) | svi bosovi se vraćaju po rasporedu | 4 | XL |

### 1.4 Tabela mapa B: cilj, šta uči, beleške
| # | Cilj i uslovi pobede (poraz je uvek pad zamka, osim ako nije drugačije navedeno) | Uči igrača | Beleške za dizajn |
|---|---|---|---|
| 1 | Uništi 2 jazbine. | osnovna petlja | Ostaje kako jeste. 2 ratnika na početku (postojeća odluka). |
| 2 | Uništi sve lair-ove. | odmor košta, krčma vraća porez, talasi | Dire Wolf vodi talas (vukovi u blizini +20% štete): nagrada na vođu se isplati. |
| 3 | Uništi lair-ove. | zamak otključava, oprema | Kovačnica je siva dok zamak nije Lv2. Veprovi su oklopljeni, pa ratnici bez opreme sporo napreduju. |
| 4 | Uništi lair-ove. Sporedno: ne izgubi nijednu zgradu. | odbrana grada | Reka sa 2-3 mosta. Trolovi dolaze preko mostova, pa su kule na prilazu mostu najbolje. |
| 5 | **Dve pobede:** uništi sve bandit kampove **ili** skupi 4000g u riznici do dana 10. | ekonomija, plen, kalendar | Prvi put postoji brojač dana. Banditi kradu, pa je zlato kod heroja u opasnosti, a plen palih se vraća. Igrač bira: rat ili trgovina. |
| 6 | Uništi 3 **Howling Stones** (mesta zadatka). Svaki ostavlja Wolfstone. Kad heroji odnesu sva 3 u zamak, otvara se Wolf King's Lair. **Pobeda: ubij Wolf King-a.** | istraživanje, relikvije, prvi bos | Ranger (`explore` 2.0) nalazi kamenje. Ko nosi kamen spori, a vukovi ga love. Prvi primer „ciljevi u fazama“. |
| 7 | Spali 3 **Outlaw Halls** (rivalske dvorane). Dok stoje, svakih 60 s kradu 5% riznice i šalju bande. | rivalsko naselje, druga gilda | Whitburg je grad koji su zauzeli odmetnici. Dvorane imaju palisadu i strelce, pa je to prvi neprijatelj koji „gradi“. |
| 8 | **Faza 1:** razbij **Crypt Prison** (čuvaju ga kosturi): izlaze 2 Priestess Lv2 i otključava se Temple. **Faza 2:** uništi sva groblja. | noć, sveta šteta, spasavanje | Groblja rađaju samo noću (×1.5). Skeleton ima štit: strele mu nanose pola štete. Besplatni heroji traže odobrenje korisnika. |
| 9 | Preživi do dana 10 po **objavljenom rasporedu talasa** (dan 2 sever, dan 4 istok, dan 6 sever + jug, dan 8 zapad...), pa **faza 2:** uništi Wyvern Roost. | raspored napada, Golden Banner, letači | HUD pokazuje kalendar talasa. Golden Banner: heroji koji stoje uz zastavu kad talas udari dobijaju nagradu. Wyvern napada zgrade, a melee ga teško stiže. |
| 10 | Odnesi **Dawn Lantern** (relikvija u kapeli) do 3 humke, jednu po jednu. Humka je neranjiva dok je fenjer ne zapečati. | nošenje predmeta | Ako nosilac padne, fenjer ostaje u kesi plena, pa ličnost odlučuje ko ga nastavlja (Rogue ga uzme, ali ga nosi „svojim putem“). Rite of Return dolazi baš ovde. |
| 11 | Izgleda kao obična mapa sa grobljima, ali uništena groblja se vraćaju kao Lv1 posle 120 s. **Skriven cilj na zamku Lv3:** otkriva se Ossuary ispod opatije. Pobeda: ubij Bone Abbot-a. | magija protiv otpornih, čitanje mape | Wraith prima 25% od fizičke štete, pa je Mage odgovor. Igrač koji ne nadogradi zamak nikad ne vidi pravi cilj. |
| 12 | Bandit Lord napada grad na dan 2, a na 50% HP **beži** u svoje uporište. Na dan 6 se **vraća** sa duplom bandom i unajmljenim trolovima. Pobeda: ubij ga (u napadu ili u uporištu). | bos u fazama, zamak Lv4 | Igrač može da ga juri u uporište pre dana 6 (rizik) ili da čeka odbranu. Gilde Lv4 daju peto mesto baš za ovu borbu. |
| 13 | Odmah na početku stiže talas (bez mirnog perioda). Zatim treba osloboditi **Highmoor Watch** na drugom kraju mape: uništi 3 opsadna logora do dana 8. **Poraz** ako stražarnica padne. | ekspedicija, brzina, rok | Knight (85 px/s) je jedini koji stigne na vreme. Prva mapa sa drugim uslovom poraza. |
| 14 | Razbij 4 **Hag Cages**. Svaka oslobađa 1-2 Berserker-a (Lv2-3) i otključava Berserker Lodge, ali svaka oslobođena grupa budi talas iz močvare. Pobeda: svi kavezi + sve vještičje kolibe. | rizik oslobađanja | Igrač bira kad će otvoriti kavez (tek kad je spreman za talas). Drowner izlazi iz vode i vuče heroje. |
| 15 | **Faza 1:** 3 **Hag Spires** čine Bog Mother neranjivom. **Faza 2:** kad padne poslednji toranj, ona izlazi i sa ostatkom močvare kreće na grad. Pobeda: ubij je. | bos u fazama (toranj -> bos -> pohod) | Brzo rušenje tornjeva pokreće pohod pre nego što je grad spreman, pa igrač mora da tempira. |
| 16 | Uništi 4 gnezda. **Svako gnezdo koje živi** na svakih 240 s izleže Elder Wyvern-a koji ostaje da ga čuva (bos se gomila). | vremenski pritisak | Svaki minut odlaganja pravi jače čuvare. Kule i Ranger-i su ključni. |
| 17 | Horda: 10 lair-ova svih porodica, bez mirnog perioda. **Dve pobede:** uništi 8 lair-ova **ili** preživi 25 minuta. | odbrana, Monk | Monk je jeftin i ne traži zlato, pa drži grad dok skupi heroji idu na lair-ove. |
| 18 | Ekspedicija: 7 **Dragon Shards** na mestima zadataka, a svaki čuva elitna verzija poznatog neprijatelja. Heroji nose krhotine u zamak. Pobeda: 7 krhotina. | velika mapa, nošenje, elite | Svaka predata krhotina budi sledećeg čuvara. Od 7 krhotina se kuje Sunforged Spear za mapu 19. |
| 19 | Zmaj napada grad na dan 1 i odleće. 3 **Fire Altars** hrane 3 glave: svaki srušen oltar ubija jednu glavu. Kad padnu sve tri, zmaj sleće. Pobeda: ubij ga. | bos koji leti, relikvija | Sunforged Spear (nosi ga heroj) nanosi ×3 zmaju. Knight ga ne pljačka, ali ga nosi (čast). |
| 20 | Svi bosovi se vraćaju po rasporedu iz različitih pravaca: Wolf King dan 2, Bone Abbot dan 4, Bandit Lord dan 6, Bog Mother dan 8, zmaj dan 10. **Dve pobede:** preživi do zore dana 12 **ili** ubij svih 5. | sve | Imena palih heroja iz hronike kampanje su ispisana na spomeniku u zamku (bez gameplay-a). Finale cele igre. |

### 1.5 Mapa sveta (grana se, ali red ostaje fiksan)
Grane spajaju mape koje ne zavise jedna od druge. Sledeća mapa traži obe grane. Novi sadržaj je
zato uvek poznat kad je potreban, bez obzira na to kojim redom igrač igra granu.

```
Beginner:  1 Green Valley -> 2 Howling Hills -> 3 Blackwood -> [4 Troll Bridge | 5 Riverford]
Advanced:  -> 6 Wolfvale -> 7 Whitburg -> [8 King's Rest | 9 Greyfell] -> 10 Gallows Hill
           -> [11 Ravenscar Abbey | 12 Stonebridge] -> 13 Highmoor
Expert:    -> 14 Blackwater Fen -> [15 Thornmere | 16 Emberpeak] -> 17 Hollow March
           -> 18 Shardfell -> 19 Dragon's Maw -> 20 The Last Banner
```

| Mapa | Otključava | Traži |
|---|---|---|
| 3 | 4 i 5 | 2 |
| 6 | 7 | 4 i 5 |
| 7 | 8 i 9 | 6 |
| 10 | 11 i 12 | 8 i 9 |
| 13 | 14 | 11 i 12 |
| 14 | 15 i 16 | 13 |
| 17 | 18 | 15 i 16 |

**Sporedni ciljevi** (zastavica na mapi sveta, ponovno igranje): po jedan na mapi, npr. „no hero
lost“, „win before day 8“, „never use a Guard Tower“. Ne utiču na otključavanje.

**Autoplay ciljevi pobede:** Beginner 95 -> 70%, Advanced 70 -> 55%, Expert 55 -> 40%. Na
mapama sa alternativnim pobedama bot cilja „lairs“ put.

### 1.6 Gradivni blokovi: 20 mapa su uglavnom podaci
**Sada:** `maps/<id>.gd::info()` je rečnik (`buildings`, `raids`, `starting_gold`, `grace_period`,
`den_growth_*`, `starting_heroes`, `new`), a `generate(kit)` postavlja lair-ove (`kit.place_dens`) i teren.
Pobeda je fiksno ukucana.

**Predlog:** novi `scripts/scenario.gd` (dete `Kingdom`-a) čita iz `info()` tri liste i pokreće
ponovo upotrebljive blokove. Nova mapa = podaci + `generate()`, a nov kod treba samo za stvarno nove
osobine.

| Blok | Šta radi | Podaci (primer) | Gde u kodu |
|---|---|---|---|
| **B1 Kalendar** | `Game.day`, dužina dana (npr. 120 s, od toga 30 s noć), HUD „Day 4“ | `"calendar": {"day_length": 120, "night": true}` | `game.gd`, `lighting.gd` (postojeći API sumraka), `hud.gd` |
| **B2 Ciljevi** | uslovi pobede/poraza sa `any_of` / `all_of` | `"victory": {"any_of": [{"type": "lairs"}, {"type": "gold", "amount": 4000, "by_day": 10}]}`, `"defeat": [{"type": "building_lost", "tag": "watch"}]` | `scenario.gd`, zamenjuje fiksnu pobedu u `kingdom.gd::_process` |
| **B3 Faze i okidači** | faza = ciljevi + akcije na kraju. Okidač = uslov -> akcije | `"triggers": [{"on": "castle_level", "value": 3, "do": [{"reveal": "ossuary"}, {"add_objective": ...}]}]`. Uslovi: `day`, `castle_level`, `site_destroyed`, `item_delivered`, `boss_hp_below`, `building_built`. Akcije: `say`, `reveal`, `spawn_wave`, `unlock_building`, `spawn_heroes`, `spawn_item`, `set_invulnerable`, `add_objective` | `scenario.gd` |
| **B4 Mesto zadatka** | Building bez rađanja: ima HP, nagradu i oznaku (`tag`). Pri uništenju ostavlja predmet ili okida akciju. Može biti neranjivo dok uslov ne važi | `kit.place_sites([{"kind": "howling_stone", "tag": "stone", "drops": "wolfstone"}])` | `building.gd` (vrsta `site`), `map_gen.gd` |
| **B5 Predmet i nošenje** | entitet na zemlji (kesa plena, relikvija). Heroj ga uzima po pravilima ličnosti (odeljak 3E), nosi ga (sporiji 15%) i predaje na cilj (`deliver_to`: zamak ili tag). Pri smrti nosioca ostaje u kesi | `"items": {"wolfstone": {"deliver_to": "castle"}, "dawn_lantern": {"deliver_to": "barrow", "consumed": false}}` | novi `item.gd` (kao `explore_flag.gd`), `hero.gd` (stanje CARRY) |
| **B6 Zatvor / kavez** | mesto zadatka koje pri uništenju stvara heroje (klasa, nivo) i okida akciju (npr. talas) | `{"kind": "hag_cage", "frees": {"berserker": [1, 2]}, "level": [2, 3], "then": {"spawn_wave": "swamp"}}` | B4 + `kingdom.gd::spawn_hero` (već postoji) |
| **B7 Rivalska dvorana** | lair koji ima i napad kule (kao Guard Tower), krade iz riznice i šalje bande po rasporedu | `{"lair": "outlaw_hall", "tower": {"damage": 10, "range": 160}, "steal_treasury": 0.05, "interval": 60}` | `building.gd` (deli kod kule) |
| **B8 Faze bosa** | lista pragova HP-a -> akcija: `retreat_to` (lair), `summon`, `enrage`, `invulnerable_while` (tag), `return_on_day` | `"phases": [{"at_hp": 0.5, "do": "retreat", "return_day": 6, "bring": ["bandit", "bandit", "cave_troll"]}]` | `monster.gd` (ključ `boss`) |
| **B9 Raspored talasa** | talasi po danu i pravcu, umesto ili pored `raids` | `"waves": [{"day": 2, "from": "north", "pack": ["wyvern"]}, {"day": 6, "from": ["north", "south"], ...}]` | `kingdom.gd::_update_raids` -> `scenario.gd` (postojeći `_direction` se ponovo koristi) |
| **B10 Elitni modifikator** | bilo koji neprijatelj ×HP, ×šteta, veći sprajt, aura i ime („Elder“, „Captain“). Nema novog arta | `{"enemy": "cave_troll", "elite": {"hp": 4.0, "damage": 1.8, "scale": 1.4, "name": "Troll Elder"}}` | `monster.gd::setup` |

Svaki blok je mali, testira se na jednoj mapi i posle se samo ponovo koristi:

| Blok | Prva mapa | Ponovo koriste |
|---|---|---|
| B1 Kalendar | 5 | 8, 9, 12, 13, 17, 20 |
| B2 Ciljevi | 5 | sve |
| B3 Okidači | 6 | 8, 11-20 |
| B4 Mesto zadatka | 6 | 10, 14, 15, 18, 19 |
| B5 Predmeti | 5 (kesa plena) | 6, 10, 18, 19 |
| B6 Zatvor | 8 | 14 |
| B7 Rivalska dvorana | 7 | 12, 13 (opsadni logori) |
| B8 Faze bosa | 6 | 11, 12, 15, 19, 20 |
| B9 Raspored talasa | 9 | 12, 17, 20 |
| B10 Elite | 16 | 18, 20 |

### 1.7 Dva sloja otključavanja **[odobreno]**
- **Kampanja određuje „šta“:** `info()["buildings"]` postaje lista **poznatih** zgrada (dopunjuje se iz
  mape u mapu, `Game.unlocked_buildings()`).
- **Zamak određuje „kada“ u partiji:** red zgrada se otključava nivoom zamka (odeljak 2), a mapa
  ima `max_castle_level` (kolona u tabeli 1.3) umesto `max_building_level`. Ovo radi i u
  skirmish-u, gde je sada sve otključano od prve sekunde.
- Okidač `unlock_building` (B3) može da doda poznatu zgradu usred mape (Temple na mapi 8,
  Berserker Lodge na mapi 14).

**Kako u kodu (kampanja):** postojeće 4 mape dobijaju `victory`/`calendar` samo tamo gde treba
(mape 1-4 ostaju „lairs“, što je i podrazumevano). `spider_woods.gd` dobija ime Blackwood (id ostaje
zbog `user://progress.cfg`). Nove mape idu u `scripts/maps/<id>.gd` i u listu kampanje u `game.gd`,
a graf ide u `world_map.gd` (`"requires": [...]` po mapi).

---

## 2. Zgrade i tehnološko stablo **[odobreno: zamak otključava zgrade]**

### Sada
Castle (3 nivoa, 3/5/8 g/s), guild_warrior i tavern (4 nivoa, kapacitet 4/4/4/5), blacksmith (3) i
**[u radu]** guild_ranger, guard_tower, marketplace. Gradnja traje 6-9 s, nadogradnja 45-180 s. Gejtovi su
`max_building_level` po mapi, `requires_castle: 3` za gilde Lv4 i `SECOND_GUILD_CASTLE_LEVEL = 3`.

### Predlog: zamak je kičma
- **Pravilo 1:** nivo zamka otključava red zgrada. Poznate, a zaključane zgrade su sive.
- **Pravilo 2:** nivo zgrade ≤ nivo zamka. Gilde Lv4 traže zamak Lv4.
- **Pravilo 3:** zamak Lv2 traži 2 zgrade, Lv3 traži 4 (jednu na Lv2), a Lv4 traži 6 (dve na Lv3).
- **Pravilo 4:** najviše jedan preduslov u vidu druge zgrade.

| Zamak | Cena / vreme | HP / prihod | Otključava | Najviši nivo zgrada | Ostalo |
|---|---|---|---|---|---|
| Lv1 Keep | - | 1500 / 3 g/s | Warriors' Guild, Tavern, Guard Tower | 1 | do 2 kule |
| Lv2 Castle | 300g / 90 s | 2000 / 5 g/s | Blacksmith, Marketplace, Rangers' Guild | 2 | do 3 kule |
| Lv3 Stronghold | 600g / 180 s | 2600 / 8 g/s | Temple, Wizard Tower | 3 | druga gilda (×2 cena, odluka korisnika), do 4 kule |
| Lv4 Citadel | 1000g / 240 s | 3200 / 11 g/s | Knights' Hall, Berserker Lodge, Monastery | 3, gilde 4 | gilde Lv4: +1 mesto |

| Red | Zgrada | Zamak | Dodatni uslov | Cena | Gradnja | Uloga | Mapa |
|---|---|---|---|---|---|---|---|
| I | Warriors' Guild | 1 | - | 200 | 20 s | Warrior | 1 |
| I | Tavern | 1 | - | 180 | 20 s | Rogue, odmor uz porez | 2 |
| I | Guard Tower [u radu] | 1 | - | 150 (+40 svaka sledeća) | 15 s | odbrana | 4 |
| II | Blacksmith | 2 | - | 250 | 25 s | oprema | 3 |
| II | Marketplace [u radu] | 2 | Tavern | 200 | 25 s | prihod, napici | 5 |
| II | Rangers' Guild [u radu] | 2 | - | 250 | 20 s | Ranger | 6 |
| III | Temple | 3 | Marketplace | 300 | 30 s | Priestess, Rite of Return | 8 |
| III | Wizard Tower | 3 | Blacksmith Lv2 | 320 | 30 s | Mage | 11 |
| IV | Knights' Hall | 4 | Blacksmith Lv3 | 350 | 30 s | Knight | 13 |
| IV | Berserker Lodge | 4 | Tavern Lv2 | 280 | 30 s | Berserker | 14 |
| IV | Monastery | 4 | Temple | 220 | 25 s | Monk | 17 |

Golden Banner (mapa 9) nije zgrada nego akcija iz trake za gradnju, kao zastavica za istraživanje.

**Nivoi i slike:** svi koncepti imaju 3 stadijuma (Watchtower/Stone/Fortified, Trade Post/Marketplace/
Trade Hall, Ranger Hut/Lodge/Hall, Burial Ground/Cemetery/Necropolis, Cave Entrance/Lair/Deep Cave).
Lv1-3 su tri slike, a Lv4 je slika Lv3 sa overlay-om (zastava, baklje).

| Zgrada | Lv2 | Lv3 | Lv4 |
|---|---|---|---|
| Warriors' Guild | Shield Wall | Cleave | +1 mesto |
| Tavern | Backstab | Vanish | +1 mesto |
| Rangers' Guild [u radu] | Eagle Eye | Volley | +1 mesto |
| Temple | Rite of Return | Blessing (oružja nanose i svetu štetu) | +1 mesto |
| Wizard Tower | Fireball (AoE, zaustavlja regeneraciju 5 s) | Frost Nova (usporava) | +1 mesto |
| Knights' Hall | Lance Charge (prvi udarac ×2) | Oath (+50% protiv nemrtvih) | +1 mesto |
| Berserker Lodge | Blood Rage (+šteta kad je ranjen) | Whirlwind (AoE) | +1 mesto |
| Monastery | Iron Body (+armor) | Vigil (leči zgrade u blizini) | +1 mesto |

**Guard Tower ne sme da zameni heroje:** 2/3/4 kule po nivou zamka, samo u `build_radius`, nema
nagrada ni XP, a cena raste.

**UI zaključanih zgrada:** u traci za gradnju siva ikona sa katancem i „Requires Castle Lv2“ /
„Requires Tavern“. U opisu nadogradnje zamka stoji „Unlocks: Blacksmith, Marketplace, Rangers'
Guild · buildings up to Lv2“, a na dugmetu „Needs 2 buildings“. Na mapi sa limitom piše „Locked on
this map“. Kad se zamak nadogradi, igra javi „The Castle is now level 2! New buildings: ...“.

**Kako u kodu:** `config.gd::BUILDINGS` (`"castle_level"`, `"requires"`, četvrti nivo zamka sa
`"requires_buildings"`, gilde Lv4 `requires_castle: 4`), `kingdom.gd::placement_error` / `build_blocked` /
`action_blocked` / `max_building_level` / `building_cost`, `hud.gd`, `selection_panel.gd`,
`Config.describe_upgrade`, `main.gd` (bot nadograđuje zamak kad mu treba zgrada).

---

## 3. Heroji

### Sada
| Klasa | Cena / obuka | HP | Šteta / cd | Domet | Brzina | Pohlepa | Povlačenje |
|---|---|---|---|---|---|---|---|
| Warrior | 110 / 15 s | 130 (+11) | 14 / 1.0 | 8 | 60 | 0.8-1.3 | 0.2-0.35 |
| Rogue | 125 / 12 s | 85 (+7) | 18 / 0.8 | 6 | 75 | 1.7-2.5 | 0.45-0.6 |
| Ranger [u radu] | 145 / 14 s | 90 (+8) | 11 / 1.3 | 90 | 70 | 0.8-1.2 | 0.35-0.5 |

Nivoi 1-10 (`XP_TO_LEVEL`), osobine na 3/5/7/9 (`HERO_FEATURES`: warrior, rogue, ranger), stat-boost
na 4 i 8, expertise na 5 i 9, ponos veterana od nivoa 4.

### A. Uloge i pravila ponašanja (konačan roster iz odeljka 5)
Svaka klasa ima **jedno pravilo ponašanja** koje igrač može da nauči i iskoristi.

| Klasa | Uloga | Pravilo ponašanja (AI) | Mapa |
|---|---|---|---|
| Warrior | tenk, branilac | hrabar, brani zgrade (`DEFEND_RANGE`) | 1 |
| Rogue | ubica važnih meta, lovac na blago | jako pohlepan, beži od 2+ (`ROGUE_CROWD`), pije. Sneak Attack ignoriše armor | 2 |
| Ranger | strelac, izviđač, protiv letača | oprezan, bira slabije mete, `explore` 2.0, kiting (`kite_distance`) | 6 |
| Priestess | lečenje, sveta šteta | **ne traži nagrade**: prati najranjenijeg heroja i deli njegovu nagradu | 8 |
| Mage | AoE magija | ignoriše nagrade < 100g, a velike ga privlače sa cele mape | 11 |
| Knight (+ Paladin) | brzi elitni borac, odgovor na napad | **čast**: ponos veterana od nivoa 1 (min. 50g), nikad ne pljačka | 13 |
| Berserker | ubica bosova | nikad se ne povlači (`retreat` 0), +šteta kad je ranjen | 14 |
| Monk | jeftin branilac grada | ne uzima zlato: brani `build_radius`, ne ide na nagrade, ne može biti opljačkan | 17 |

### B. Brojevi
Kolona armor važi samo ako se usvoji model iz odeljka 6 **[u diskusiji]**.

| Klasa | Cena / obuka | HP (+/lvl) | Šteta / cd | Tip | Domet | Brzina | Armor | Pohlepa | Povlačenje |
|---|---|---|---|---|---|---|---|---|---|
| Warrior | 110 / 15 s | 130 (+11) | 14 / 1.0 | fiz | 8 | 60 | 10 | 0.8-1.3 | 0.2-0.35 |
| Rogue | 125 / 12 s | 85 (+7) | 18 / 0.8 | fiz | 6 | 75 | 3 | 1.7-2.5 | 0.45-0.6 |
| Ranger [u radu] | 145 / 14 s | 90 (+8) | 11 / 1.3 | fiz | 90 | 70 | 5 | 0.8-1.2 | 0.35-0.5 |
| Priestess | 150 / 20 s | 80 (+7) | 6 / 1.5 + heal 15/2 s | sveta | 90 | 58 | 3 | 0 | 0.4-0.5 |
| Mage | 170 / 22 s | 70 (+6) | 16 AoE r40 / 1.8 | magija | 110 | 55 | 0 | 1.3-2.0 | 0.4-0.55 |
| Knight | 240 / 25 s | 160 (+12) | 16 / 1.1 | fiz | 10 | 85 | 20 | 0.8-1.1 | 0.25-0.35 |
| Berserker | 160 / 18 s | 150 (+13) | 20 / 1.0 | fiz | 8 | 62 | 0 | 1.0-1.4 | 0 |
| Monk | 80 / 12 s | 100 (+9) | 9 / 0.7 | sveta | 6 | 66 | 5 | 0 | 0.3-0.4 |

**Kapacitet:** 4 po gildi (Lv4 = 5), jedna gilda po vrsti i druga na zamku Lv3. Predlažem da ostane
4/4/4/5. Na mapi 20 kraljevstvo realno ima 14-20 heroja.

### C. Krivulja nivoa i osobine
`XP_TO_LEVEL` ostaje. `XP_DEN` 150 -> `100 × lair_level`. Bos daje 400 XP svim herojima u
`XP_SHARE_RADIUS`. Osobine (isti ritam 3/5/7/9):

| Klasa | 3 | 5 | 7 | 9 |
|---|---|---|---|---|
| Ranger [u radu, ostaje] | Steady Aim | Double Shot | Camouflage | Deadeye |
| Priestess | Mend (leči i sebe) | Prayer of Healing (r80) | Sanctuary (+armor meti) | Martyr (jednom sprečava smrt saveznika) |
| Mage | Spark (+1 meta) | Arcane Reach (+20 domet) | Mana Shield (20 štete po borbi) | Meteor (svaki 5. napad 3× AoE) |
| Knight | Rally (heroji u r100 +10% štete) | Ride Down (juriš na metu > 80 px) | Bulwark (+armor ako brani zgradu) | Champion (+1 meta svakog udarca) |
| Berserker | Thick Hide (+15% HP) | Frenzy (+brzina napada ispod 50% HP) | Bloodlust (leči 10% pri ubistvu) | Undying (jednom po borbi preživi sa 1 HP) |
| Monk | Calm (ne beži od letača) | Palm Strike (omamljuje 1 s) | Inner Fire (sveta aura r60) | Ascetic (svaka pobeda leči sve u r80) |

`slippery` (+0.5 dodge protiv napadača) je prejak kad se sabere sa drugim izvorima. Predlog je
+0.25 (veza sa odeljkom 6).

### D. Oprema i napici
- Oružje ostaje „+šteta“, ali se ime prikazuje po klasi (`BASE_GEAR` [u radu] već ima imena po klasi).
- Oklop daje HP (sada), a sa modelom iz odeljka 6 i armor.
- Napici [u radu]: `POTIONS` 15/25/40g, `POTION_MAX` 1, `POTION_USE_AT` 0.4. Predlog: od mape 13
  `POTION_MAX` 2 (veće mape, duže ekspedicije).

### E. Smrt, vrednost i plen **[odobreno]**
U Darkest Dungeon-u je trajna smrt srž odnosa prema herojima, ali je tamo spisak heroja dubok. Kod nas
je plitak, pa svaka smrt mora nešto da znači i da ostavi trag.

1. **Smrt ostaje trajna.**
2. **Hronika palih:** ime, klasa, nivo, broj ubistava, mapa i dan. Prikazuje se na ekranu kraja mape i
   na mapi sveta, a na mapi 20 na spomeniku. Na mestu smrti ostaje krst (prop).
3. **Plen (kesa):** pali heroj ostavlja **kesu** sa njegovim zlatom, nošenim predmetima (relikvije,
   neiskorišćeni napici) i **50% vrednosti kupljene opreme** (oprema se „pretopi“, pa se predmeti
   opreme ne prenose, a pravila ostaju prosta). Kesa ostaje 120 s, a posle toga zlato propada,
   dok relikvije ostaju zauvek (bez toga se ciljevi tipa „nošenje“ ne bi mogli završiti).
4. **Ko uzima kesu, po ličnosti:**

| Klasa | Ponašanje prema kesi | Šta radi sa plenom | Parametri (predlog) |
|---|---|---|---|
| Rogue | **uvek** pljačka, skreće i usred lova. Jedina granica: ne ulazi u gužvu (2+ neprijatelja) | zadržava sve | `loot_bias` 2.5, bez max udaljenosti, quip „Finders keepers.“ |
| Warrior | uzima ako je usput | zadržava | `loot_bias` 0.6, max 150 px od trenutnog puta |
| Ranger | uzima ako je bezbedno (nema neprijatelja u r150) | zadržava | `loot_bias` 1.0, `loot_safe` |
| Priestess | uzima i **vraća riznici** (zlato ide kraljevstvu bez poreza) | 100% riznici, relikvije na cilj | `loot_mode` „return“ |
| Mage | ignoriše zlato ispod 30g, uvek uzima relikvije | zadržava | `loot_min` 30 |
| Knight | **zlato je ispod njegove časti**, ali uvek nosi relikvije (čast pohoda) | relikvije na cilj | `loot_gold` false |
| Berserker | ignoriše dok se bori, a posle borbe uzima ako je blizu | zadržava | `loot_bias` 0.8, samo van borbe |
| Monk | ne dira zlato, ali odnosi kesu u hram ili zamak | 100% riznici | `loot_mode` „return“ |
| bilo ko sa pohlepom ≥ 1.6 | skreće po formuli nagrade: `zlato × greed / (dist + BOUNTY_DISTANCE_BIAS)` | zadržava | postojeći `_find_bounty` |

Posledice za igrača: Rogue „čisti“ bojište, ali zlato ostaje kod njega, pa ga krčma i pijaca vrate
kroz porez. Priestess i Monk vraćaju zlato direktno. Relikviju koju Rogue podigne on nosi do cilja,
ali sporije i zaobilazno. Igrač može da stavi nagradu na kesu (kao na zastavicu) da bi privukao
druge heroje.
5. **Rite of Return** (Temple Lv2, mapa 10): u roku od 60 s posle smrti oživljavanje za `40 × nivo`,
   obuka 20 s, a heroj gubi deo XP-a do praga trenutnog nivoa. Kesa ostaje na zemlji (plen se ne vraća).

**Kako u kodu:** `item.gd` (kesa = predmet sa `gold` i `items`, grupa „loot“), `kingdom.gd::on_killed`
(stvara kesu kod smrti heroja), `hero.gd::_find_bounty` (grupa „loot“ uz `loot_*` iz `Config.HEROES`),
`game.gd` (hronika u `stats`, zapis u `user://progress.cfg`), `hud.gd` (ekran kraja i roster).

---

## 4. Neprijatelji **[odobreno: uloge kao podaci]**

### Sada
`wolf` + [u radu] `bandit`, `cave_troll`, `skeleton`, `wraith` sa osobinama kao podacima
(`steal_gold`, `regen`, `ignores_armor`, `ranged`, `prefers_heroes`, `undead`). `Config.LAIRS` sa
`lair_level` 1-3 i `LAIR_LEVEL` (+50% HP, +1 nivo čudovišta, +1 max_alive po nivou).

### A. Porodice i uloge (posle revizije iz odeljka 5)
| Porodica (lair) | Neprijatelj | Uloga | HP | Šteta / cd | Brzina | Osobine (podaci) | Mapa |
|---|---|---|---|---|---|---|---|
| Šuma (Wolf Den) | Wolf | roj | 28 | 5 / 0.9 | 70 | - | 1 |
| | Dire Wolf | vođa | 90 | 10 / 1.0 | 72 | `pack_leader` (+20% štete vukovima u r120) | 2 |
| | Wild Boar | oklopljeni juriš | 110 | 12 / 1.4 | 55 | `charge` ×1.8, prvi udarac ×2, armor 15 | 3 |
| | Forest Spirit | skriveni caster | 70 | 9 / 1.6 | 50 | `ranged` 100, `stealth` (vidljiv < 90 px), magija | 6 |
| Pećina / odmetnici (Cave, Outlaw Hall) | Bandit [u radu] | lopov | 50 | 6 / 1.1 | 55 | `steal_gold` 8, `prefers_heroes` | 5 |
| | Bandit Archer | strelac | 40 | 6 / 1.4 | 55 | `ranged` 120 | 7 |
| | Cave Troll [u radu] | razbijač | 160 | 14 / 1.5 | 40 | `regen` 3, `building_damage` ×2, **`resist.magic` 0.3** | 4 |
| | Wyvern | letač | 160 | 15 / 1.2 | 85 | `flying`, `prefers_buildings` | 9 |
| Groblje (Graveyard) | Skeleton [u radu] | oklopljeno jezgro | 55 | 8 / 1.2 | 40 | `undead`, **`shield`: strele i kule ×0.5** | 8 |
| | Ghoul | roj | 45 | 7 / 0.8 | 75 | `lifesteal` 0.3, `undead` | 10 |
| | Wraith [u radu] | magijski strelac | 70 | 11 / 1.6 | 60 | `ranged` 90, `ignores_armor`, **`resist.physical` 0.75** | 11 |
| Močvara (Hag Hut) | Drowner | zasedač | 80 | 9 / 1.2 | 45 (75 u vodi) | `ambush` (skriven u vodi), `drag` (vuče heroja 40 px) | 14 |
| | Bog Hag | podrška neprijatelja | 65 | 8 / 1.6 | 45 | `ranged` 100, `curse` (−armor 6 s), `heals_allies` 10/3 s | 14 |
| | Giant Leech | roj | 50 | 4 / 0.8 | 50 | `attach` (DoT 3/s 5 s, heroj beži ranije) | 15 |
| | Toad | kontrola | 90 | 7 / 1.4 | 45 | `ranged` 80, `pull` (vuče heroja iz grupe), otrov | 15 |

### B. Lair-ovi sa 3 nivoa
[u radu] HP, broj i nivo po `lair_level`. Predlog dodaje **sastav po nivou** (npr. Cave Lv1 samo
banditi, troll od Lv2), **rast nivoa tokom mape** (svaki lair sam, na `den_growth_interval`, do
`den_max_level` po mapi, a lair pod napadom ne raste), **sliku po nivou** i `XP 100 × nivo`.

### C. Talasi napada
`raids.pack` (lista vrsta) i `size_cap` (gornja granica veličine, a posle nje raste samo nivo).
Poruka koristi `Config.plural`. Na mapama sa rasporedom važi B9 (odeljak 1.6).

### D. Bosovi i elite
| Boss | Mapa | HP | Šteta / cd | Faze (B8) | Art |
|---|---|---|---|---|---|
| Wolf King | 6, 20 | 900 | 22 / 1.3 | zavija na 66% i 33%: doziva 3 vuka | koncept postoji |
| Bone Abbot | 11, 20 | 1100 | 18 / 1.5 magija | podiže kosture iz leševa, `resist.physical` 0.4, skriven do zamka Lv3 | **treba koncept** |
| Bandit Lord | 12, 20 | 1300 | 26 / 1.4 | 50%: beži, vraća se na dan 6 sa bandom i trolovima | koncept postoji |
| Bog Mother | 15, 20 | 1600 | 20 / 1.6 | neranjiva dok stoje Hag Spires, zatim pohod na grad | **treba koncept** |
| Elder Wyvern (mini) | 16 | 450 | 20 / 1.2 | čuvar gnezda (B10 elite od Wyvern-a) | elite, bez novog arta |
| Three-Headed Dragon | 19, 20 | 3000 (3×1000) | 3×18 / 1.8, vatra u konusu | svaka glava vezana za Fire Altar, posle 3 oltara sleće | koncept postoji |
| Čuvari krhotina (7) | 18 | ×4 HP | ×1.8 | B10 elite poznatih neprijatelja | bez novog arta |

**Kako u kodu:** `config.gd::ENEMIES`/`LAIRS` (nove vrste, osobine, `boss`, `phases`),
`monster.gd` (kratke grane po osobini, faze bosa), `unit.gd` (projektil je već deljen sa kulom i
Ranger-om [u radu]), `building.gd` (sastav po nivou lair-a, slike), `kingdom.gd::_update_raids`.

---

## 5. Revizija rostera: heroji i neprijatelji **[predlog]**

### 5.1 Inventar
| Izvor | Heroji | Neprijatelji |
|---|---|---|
| Igra (+ u radu) | Warrior, Rogue, Ranger | Wolf, Bandit, Cave Troll, Skeleton, Wraith |
| Koncepti | Warrior, Ranger, Knight, Priestess, Mage, Outrider, Berserker, Monk, Rogue; Town Guard (NPC) | Wolf, Dire Wolf, Wild Boar, Forest Spirit, Skeleton, Ghoul, Wraith, Cave Troll, Bandit, Wyvern, Drowner, Bog Hag, Giant Leech, Toad; bosovi Dragon, Wolf King, Bandit Lord |
| Roblox prototip | Warrior, Ranger, Rogue, Healer, Necromancer, Wizard, Barbarian, Monk, Dwarf, Guard, Elf, Paladin | Goblin, Wolf, Giant Spider, Bandit, Goblin Shaman, Skeleton, Harpy, Goblin King, Troll, Orc, Wraith, Minotaur, Ogre, Vampire, Stone Golem, Wyvern, Demon, Lich, Dragon |

### 5.2 Heroji: preklapanja i odluke
| Kandidat | Preklapa se sa | Predlog | Zašto |
|---|---|---|---|
| Healer (prototip) | Priestess | **spojiti** u Priestess | ista uloga, koncept postoji |
| Wizard (prototip) | Mage | **spojiti** u Mage | isto |
| Barbarian (prototip) | Berserker | **spojiti** u Berserker | isto |
| Paladin (prototip) | Knight + Priestess | **spojiti u Knight-a** (Oath na Lv3: +50% protiv nemrtvih) | Knight ima koncept. Paladin bi bio treći heroj za nemrtve |
| Outrider (koncept) | Ranger (izviđanje, beži prvi) | **izbaciti kao klasu**. Art koristiti za Ranger-a od nivoa 7 (izgled veterana) | dve klase za izviđanje i bežanje razvodnjavaju i Ranger-a i Rogue-a |
| Elf (prototip) | Ranger | **izbaciti** | isti strelac |
| Dwarf (prototip) | Warrior | **izbaciti** | spori tenk, druga verzija Warrior-a |
| Guard (prototip) / Town Guard (koncept) | Monk, Guard Tower | **nije heroj**: kasnije kao posada kule (vizuelno) | heroj koji ne lovi postoji već u Monk-u |
| Necromancer (prototip) | Priestess (temple slot) | **kasnije, opciono:** Dark Altar kao **isključiva** alternativa Temple-u na zamku Lv3 (bira se jedno). Necromancer podiže kosture | zanimljiv izbor, ali se tematski sudara sa neprijateljskim grobljem, pa nije za prvo izdanje |

**Rezultat: 8 klasa** (Warrior, Rogue, Ranger, Priestess, Mage, Knight, Berserker, Monk), od kojih
svaka ima drugo pravilo ponašanja i drugi odnos prema zlatu:

| Odnos prema zlatu | Klase |
|---|---|
| pohlepni | Rogue, Mage |
| umereni | Warrior, Ranger, Berserker |
| čast | Knight |
| ne uzimaju zlato | Priestess, Monk |

### 5.3 Neprijatelji: preklapanja i odluke
| Kandidat | Predlog | Zašto |
|---|---|---|
| Goblin, Goblin Shaman, Goblin King | **izbaciti** (mape ih sada pominju samo kao fallback) | nema koncepta. Ulogu „brojnih napadača“ pokrivaju banditi, a „podrške neprijatelja“ Bog Hag |
| Giant Spider (otrov) | **izbaciti**, otrov prelazi na Toad-a | nema koncepta. Ime mape Spider Woods se menja |
| Harpy | **izbaciti**, Wyvern je letač | jedan letač je dovoljan za lekciju „treba strelac“ |
| Orc | **izbaciti** | uloga „jezgro u grupi“ je Bandit |
| Minotaur (juriš), Ogre (ruši zgrade) | **izbaciti**: juriš ima Wild Boar, rušenje Cave Troll | iste uloge, a koncepti postoje za Boar i Troll |
| Vampire (lifesteal) | **izbaciti**, lifesteal ima Ghoul | isto |
| Stone Golem (otporan na strele) | **izbaciti kao jedinicu**, ulogu dobija **Skeleton sa štitom** (koncept ima štit) | popunjava rupu „neprijatelj koji kažnjava strelce“ bez novog arta |
| Demon, Lich | **izbaciti** | finale nosi zmaj iz koncepta. Bone Abbot je naš nemrtvi bos |
| Giant Leech + Ghoul | razdvojiti: Ghoul krade život, Leech se kači (DoT, plaši heroja) | inače dve iste uloge |

### 5.4 Uloge neprijatelja i rupe
| Uloga neprijatelja | Ko | Šta traži od igrača |
|---|---|---|
| Roj | Wolf, Ghoul, Leech | AoE (Mage, Cleave, Whirlwind), kule |
| Oklopljeno jezgro | Wild Boar, Skeleton | magija ili Sneak Attack (ignoriše armor), oprema |
| Strelac / caster | Bandit Archer, Forest Spirit, Wraith, Bog Hag | brz ubica (Rogue, Knight) |
| Razbijač / regeneracija | Cave Troll | kiting (Ranger), Fireball zaustavlja regeneraciju, Berserker |
| Letač | Wyvern | samo dometni napad: Ranger, Mage, Priestess, kule |
| Otporan na fizičku štetu | Wraith, Bone Abbot | magija i sveta šteta |
| Lopov | Bandit | heroji bez zlata (Monk), Knight (oklop) |
| Podrška neprijatelja | Dire Wolf, Bog Hag | nagrada na vođu |
| Kontrola | Drowner, Toad | grupa (Priestess prati, Warrior drži) |

Rupe koje su sada popunjene: neprijatelj koji kažnjava strelce (štit kod Skeleton-a), otpornost na
magiju (Cave Troll 0.3, da Mage ne bude odgovor na sve), protivnik krađe (Monk) i podrška
neprijatelja (Bog Hag, Dire Wolf). Svaka uloga neprijatelja ima bar jedan odgovor, a svaka klasa
heroja ima bar jednu jaku i jednu slabu stranu (matrica ispod).

### 5.5 Matrica kontri (heroj protiv uloge neprijatelja)
`++` jak odgovor, `+` dobar, `0` neutralan, `−` slab, `−−` loš izbor.

| Heroj \ neprijatelj | Roj | Oklop | Strelac/caster | Razbijač | Letač | Otporan na fiz. | Lopov | Bos |
|---|---|---|---|---|---|---|---|---|
| Warrior | + (Cleave) | 0 | − | + (drži) | − | −− | + | + (tenk) |
| Rogue | −− (beži) | + (ignoriše armor) | ++ | − | − | − | − (nosi zlato) | + (uz tenka) |
| Ranger | 0 | − (štit) | 0 | ++ (kiting) | ++ | − | + | + |
| Priestess | − | 0 | − | 0 | + | ++ (sveta) | ++ (bez zlata) | + (održava) |
| Mage | ++ | ++ | 0 | + (Fireball) | + | ++ | − (krhak) | 0 |
| Knight | + | + | ++ (juriš) | + | − | − (Oath + protiv nemrtvih) | ++ | + |
| Berserker | + | + | − | ++ | −− | − | 0 | ++ |
| Monk | 0 | 0 | 0 | 0 | − | + | ++ | − |
| Guard Tower | + | − | − | + | ++ | − | 0 | − |

**Ocena matrice:** svaka kolona ima bar jedan `++`, a svaki red bar jedan `++` i bar jedan `−`.
Nijedna klasa nije dobra protiv svega. Mage ima tri `++`, ali je najskuplji, najsporiji i najkrhkiji.
Zato je i Cave Troll otporan na magiju. Matrica je ujedno vodič za dizajn mapa: svaka mapa iz
odeljka 1 traži bar jednu kolonu na koju je nova klasa te mape odgovor (Ranger -> letači i trolovi,
Priestess -> nemrtvi, Knight -> rok i strelci, Berserker -> bosovi).

**Kako u kodu:** isključivo podaci u `config.gd` (`resist`, `shield`, `ignores_armor` na Sneak Attack)
i jedna izmena u `hero.gd::_find_bounty`: heroj množi „opasnost“ mete po matrici (npr. Rogue izbegava
rojeve, heroj bez magije izbegava Wraith-a). Matrica se proverava autoplay-om (gubici po klasi).

---

## 6. Model stata **[u diskusiji]**

Ovaj odeljak čeka odluku korisnika i ne treba ga implementirati.

### Sada
Šteta × (1 + expertise) + Sneak Attack, uz Backstab (25%, ×3) i Cleave (50% u r30). Odbrana:
Shield Wall ×0.75, Tough ×0.85, a dodge se sabira bez granice (do 75% protiv napadača). Rast
čudovišta: +30% HP i +25% štete po nivou.

### Predlog za diskusiju
- **Armor:** `taken = dmg × 50 / (50 + armor)` (samo fizička šteta). Shield Wall +15, Tough +10, oklop
  iz kovačnice HP + armor. `ignores_armor` (Wraith) i Sneak Attack preskaču formulu.
- **Tipovi štete:** `physical`, `magic`, `holy` (holy je magija sa ×1.5 protiv `undead`). `resist.<tip>`
  na neprijatelju.
- **Evasion:** jedan zbir sa granicom `EVASION_CAP = 0.35`.
- **Krit (opciono):** `crit`, `CRIT_MULT` 2.0. Backstab ×3 može da ostane ako je zabavniji.
- **Indeks snage za balans:** `sqrt(efektivni_HP × DPS)`. Pravilo: čudovište nivoa M ≈ heroj nivoa 2M−1.

| Nivo kampanje | Nivo čudovišta | Lair nivoi | Najviši heroj na kraju |
|---|---|---|---|
| Beginner (1-5) | 1-2 | 1-2 | 3-6 |
| Advanced (6-13) | 2-3 + bosovi | 2-3 | 6-8 |
| Expert (14-20) | 3-5 + bosovi | 3 | 8-10 |

**Napomena:** matrica kontri iz odeljka 5 traži bar `resist` i `shield`. To može da se uvede i bez
celog armor modela (kao množilac na neprijatelju), pa odeljak 5 ne zavisi od ove odluke.

---

## 7. Ekonomija

### Sada
Zamak 3/5/8 g/s, ubistvo 5g kraljevstvu, porez krčme 60-90%, porez kovačnice 50%, pijaca [u radu]
+2/3/4 g/s i napici. Neiskorišćena nagrada se vraća. (`docs/DESIGN.md` još navodi zastarelu
ekonomiju: +10g na 4 s, regrut 60g.)

### Predlog
Zlato treba da kruži: nagrade idu herojima, heroji troše u gradu, a deo se vraća kroz porez.

| Izvor / trošak | Predlog |
|---|---|
| Zamak Lv4 | 11 g/s |
| Bos | 50g kraljevstvu + velika nagrada heroju |
| Hram | odmor 2 g/s (porez 80%), lečenje 25/s |
| Plen palih | Priestess i Monk vraćaju 100% riznici |
| Bandit / Outlaw Hall | krade od heroja / iz riznice (5% na 60 s) |
| Guard Tower | 150 + 40 za svaku sledeću |
| Rite of Return | 40 × nivo |
| Nagrada | dodati 800 od mape 6 (bosovi) |
| Golden Banner | 100g po postavljanju + isplata herojima koji su uz zastavu kad talas udari |

**Ciljevi tempa (autoplay, `_result_stats`):**
| Nivo | Trajanje | Zlata ukupno | Heroja na kraju | Udeo prihoda iz poreza |
|---|---|---|---|---|
| Beginner | 10-20 min | 2.5-5k | 4-9 | 5-20% |
| Advanced | 18-28 min | 5-10k | 8-14 | 20-30% |
| Expert | 25-40 min | 10-18k | 12-20 | 25-35% |

Mapa 5 (ekonomski cilj 4000g do dana 10) je provera da li petlja radi: ako bot ne može da je
dobije „trgovinom“, porez je preslab.

---

## 8. Šta igri još nedostaje

| Prioritet | Stavka | Status |
|---|---|---|
| P1 | Roster heroja (lista, klik = kamera) | uz odobrenu vrednost heroja |
| P1 | Ekran kraja mape + hronika palih | **[odobreno]** |
| P1 | Raznolikost ciljeva | rešava se blokovima B1-B10 (odeljak 1.6) |
| P2 | Dan/noć u gameplay-u | B1, prvi put na mapi 8 |
| P2 | Sporedni ciljevi na mapi sveta | odeljak 1.5 |
| P2 | Događaji (lutajući bos, karavan, pomračenje) | kasnije, kao okidači B3 |
| P3 | Pregled aktivnih nagrada | rešava preklapanje zastavica nagrada |
| P3 | Moral (pad saveznika: retreat +0.1 na 30 s) | blag modifikator |
| P3 | Tax collector NPC (koncept postoji) | posle novog standarda jedinica |

---

## 9. Ponavljanje svih odluka

| Tema | Status |
|---|---|
| Zamak otključava zgrade (dva sloja), `max_castle_level`, zamak Lv4 | **[odobreno]** |
| Uloge neprijatelja kao podaci | **[odobreno]** |
| Vrednost heroja: hronika, plen sa pravilima ličnosti, Rite of Return | **[odobreno]** |
| Model stata (armor, evasion, krit) | **[u diskusiji]** |
| Kampanja od 20 mapa, nivoi, graf | [predlog] |
| Besplatni heroji iz spasavanja (mape 8 i 14) | [predlog], traži odobrenje po pravilu iz PLAN.md |
| Roster: 8 klasa, spajanja i izbacivanja (5.2, 5.3) | [predlog] |
| Novi bosovi bez koncepta (Bone Abbot, Bog Mother) | [predlog], traži koncept art |
| Necromancer / Dark Altar kao isključiva alternativa Temple-u | [predlog], kasnije |

---

## 10. Plan po koracima (za odobravanje stavku po stavku)

Posle svakog koraka igra radi i autoplay balans se ponovo proverava. (A) = traži art.

| # | Korak | Fajlovi / sistemi | Zavisi od |
|---|---|---|---|
| 1 | Čišćenje: poruka talasa sa `Config.plural`, `raids.pack`, `size_cap`, opis Spider Woods -> Blackwood, `DESIGN.md` | `kingdom.gd`, `maps/*.gd`, `docs/DESIGN.md` | - |
| 2 | **[odobreno]** Zamak otključava zgrade: `castle_level`, `requires`, `max_castle_level`, poznate zgrade, nivo zgrade ≤ nivo zamka, zamak Lv4 | `config.gd`, `kingdom.gd`, `maps/*.gd`, `game.gd` | - |
| 3 | **[odobreno]** UI zaključanih zgrada + bot nadograđuje zamak | `hud.gd`, `selection_panel.gd`, `main.gd` | 2 |
| 4 | **[odobreno]** Roster heroja + ekran kraja + hronika palih | `hud.gd`, `game.gd` | - |
| 5 | **[odobreno]** Plen: `item.gd` (kesa), `loot_*` po klasi, nagrada na kesu | `item.gd`, `hero.gd`, `kingdom.gd`, `config.gd` | - |
| 6 | **[odobreno]** Osobine neprijatelja kao podaci (`charge`, `pack_leader`, `shield`, `resist`) + Dire Wolf, Wild Boar (A: koncept šume) | `monster.gd`, `config.gd` | - |
| 7 | Lair: sastav po nivou, rast tokom mape, slika po nivou | `building.gd`, `config.gd::LAIRS` (A) | 6 |
| 8 | B1 Kalendar + B2 Ciljevi (`scenario.gd`), mapa 5 Riverford (alternativna pobeda) | `scenario.gd`, `game.gd`, `hud.gd`, `maps/riverford.gd` | 5 |
| 9 | B3 Okidači + B4 Mesta zadatka + B5 Nošenje + B8 Faze bosa, mapa 6 Wolfvale (Wolf King) | `scenario.gd`, `building.gd`, `hero.gd` (CARRY), `monster.gd` (A: Wolf King) | 8 |
| 10 | B7 Rivalska dvorana + Bandit Archer, mapa 7 Whitburg | `building.gd`, `config.gd` (A) | 9 |
| 11 | B6 Zatvor + Temple + Priestess + noć, mapa 8 King's Rest | `hero.gd` (praćenje grupe), `lighting.gd` (A) | 9 |
| 12 | B9 Raspored talasa + Golden Banner + Wyvern (`flying`), mapa 9 Greyfell | `scenario.gd`, `monster.gd`, `hud.gd` (A) | 8 |
| 13 | Ghoul + Rite of Return, mapa 10 Gallows Hill (Dawn Lantern) | `config.gd`, `kingdom.gd` (A) | 11 |
| 14 | Wizard Tower + Mage + magija/sveta šteta, mapa 11 (Bone Abbot) | `hero.gd`, `entity.gd` (A + koncept bosa) | 9, 13 |
| 15 | Bandit Lord u fazama, mapa 12 Stonebridge | `monster.gd` (A) | 9, 10 |
| 16 | Knights' Hall + Knight + rok i drugi uslov poraza, mapa 13 Highmoor | `config.gd`, `hero.gd` (A) | 15 |
| 17 | Močvara (Drowner, Bog Hag, Leech, Toad), Berserker, mape 14-15 | `monster.gd`, `hero.gd` (A + koncept Bog Mother) | 11, 16 |
| 18 | B10 Elite, mape 16-18 (gnezda, horda + Monk, ekspedicija) | `monster.gd`, `maps/*.gd` (A: Monk) | 17 |
| 19 | Zmaj i finale, mape 19-20 | `monster.gd`, `maps/*.gd` (A) | 18 |
| 20 | Mapa sveta sa grafom i sporednim ciljevima | `world_map.gd`, `game.gd` | 8 |
| - | Model stata (odeljak 6) | `entity.gd`, `hero.gd`, `config.gd` | **čeka odluku** |

**Prvi talas (bez novog arta):** koraci 1-5, a posle njih autoplay balans 4 postojeće mape. Zatim
korak 6 (koncept šume postoji) i korak 8 (prvi novi cilj).

---

## Izvori (referenca, ništa nije preuzeto)
- Majesty (struktura kampanje u nivoima Beginner/Advanced/Expert, različiti uslovi pobede, palata
  otvara hramove i magiju, pijaca kao prihod, oživljavanje):
  [Majesty quest liste (ludo.guide)](https://www.ludo.guide/guide/cookie-run-kingdom/majesty-the-fantasy-kingdom-sim-advanced-quests),
  [Majesty walkthrough (strategygamers)](https://strategygamers.com/walkthrough/majecty-the-fantasy-kingdom-sim),
  [Majesty Gold HD: All Buildings Guide](https://gameplay.tips/guides/6588-majesty-gold-hd.html),
  [Majesty 2 Strategy Guide](https://www.alteredgamer.com/majesty-2/50461-majesty-2-strategy-guide),
  [Game Informer: Majesty 2 review](https://www.gameinformer.com/games/majesty_2_the_fantasy_kingdom_sim/b/pc/archive/2009/10/08/review.aspx)
- StarCraft II kampanja (nova jedinica po misiji, 3 fiksne misije pa izbor redosleda):
  [Liquipedia: Campaign](https://liquipedia.net/starcraft2/Campaign),
  [Wikipedia: Wings of Liberty](https://en.wikipedia.org/wiki/StarCraft_II:_Wings_of_Liberty),
  [TV Tropes: Wings of Liberty](https://www.tvtropes.org/pmwiki/pmwiki.php/VideoGame/WingsOfLiberty)
- Warcraft III (XP po nivou, smanjen XP od slabih protivnika, upkeep):
  [Warcraft Wiki: Hero](https://warcraft.wiki.gg/wiki/Hero_unit),
  [Classic Battle.net: Upkeep](https://classic.battle.net/war3/basics/upkeep.shtml)
- Age of Empires II (napredak u doba traži zgrade iz prethodnog doba):
  [ageofempires.com: Advancing](https://www.ageofempires.com/learn-to-play/advancing-aoe2/),
  [Liquipedia: Castle Age](https://liquipedia.net/ageofempires/Castle_Age)
- Darkest Dungeon (trajna smrt, dubok spisak heroja):
  [Game Developer: deep bench](https://gamedeveloper.com/design/encouraging-the-player-to-have-a-deep-bench-darkest-dungeon),
  [Game Developer: Affliction system](https://gamedeveloper.com/design/game-design-deep-dive-i-darkest-dungeon-s-i-affliction-system)
- Kingdom Rush (retko uvođenje neprijatelja, oklopljeni neprijatelji, tempo talasa):
  [Game Developer: Kingdom Rush campaign level design](https://www.gamedeveloper.com/design/kingdom-rush---the-wonderful-campaign-level-design),
  [mechanicsofmagic: Kingdom Rush](https://mechanicsofmagic.com/?p=2124)
- Northgard (više uslova pobede, zima kao ritam pritiska):
  [Game Developer: multiple victory states](https://gamedeveloper.com/design/crafting-the-multiple-victory-states-of-the-rts-i-northgard-i-),
  [PC Gamer: Northgard](https://www.pcgamer.com/northgard-is-like-a-viking-themed-age-of-empires-with-dynamic-seasons/)
- Interno: `c:\Users\Nemanja\work\RobloxGames\majesty_blox\src\shared\Config.luau` (12 klasa heroja,
  19 neprijatelja, GuardTower, Marketplace, RangerLodge, TempleOfLight, WizardTower, Cathedral),
  `concept/*.png`.
