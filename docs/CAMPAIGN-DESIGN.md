# Dizajn kampanje: 8 mapa demoa (FINAL, v2)

**FINAL (v2), 2026-11-29.** Revidirano po [CAMPAIGN-AUDIT.md](CAMPAIGN-AUDIT.md): urađeni su svi MORA i TREBALO BI, a LEPO BI BILO gde je jeftino. Odluke su u odeljku 6. One označene „privremeno, glavna sesija“ čekaju potvrdu korisnika.

Ovo je dizajn, ne kod. Struktura ostaje kao u [PLAN.md](PLAN.md):
- 2 lake, 3 srednje i 3 teške mape;
- graf 1 → 2 → [3 | 4] → 5 → [6 | 7] → 8;
- nivo zamka po mapi i raspored sadržaja.

Menjaju se ciljevi i događaji.

**Kako se mape prave (odluka korisnika):**
- Mape 1-2 su fiksne: izabrani seed plus ručne dorade.
- Mape 3-8 su polu-nasumični šabloni po zonama: srednje su M, teške L.
- Ako generator nije stabilan, sve mape kampanje dobijaju ručno napravljen fiksni dizajn. Zato nijedan događaj ne sme da zavisi od zona: sve se oslanja na stanja jazbina i markere (odeljak 0).

**Princip:** na svakoj mapi drugačije pobeđuješ. Svaka mapa ima jedan svoj potpisni pritisak i jedan trenutak koji okrene tok. Sve se postiže indirektno, preko bountija, gradnje i ekonomije.

## 0. Opšta pravila (važe za sve mape)

### 0.1 Ciljevi mape zamenjuju „sve jazbine“
- Ako mapa u `info()` zada `objectives`, pobedu i poraz određuju SAMO oni. Važi i za fiksne mape i za mape po zonama.
- Pravilo „sve jazbine“ (`dens_left()==0`) i automatsko „80% na L“ važe samo za mape bez sopstvenih ciljeva, odnosno za random i skirmish.
- Bossovi ostaju obavezni (PLAN): na mapi sa bossom, „ubij bossa“ je uvek deo pobede.
- Poraz je uvek i pad zamka.

### 0.2 Stanja jazbine (nova mehanika, nezavisna od zona)
Svaka jazbina ima zastavicu `state`. Radi i na fiksnim mapama, jer ne koristi `ZoneState`.

| Stanje | Rađa / talasi | Heroji sami napadaju | Bounty | Broji se za ciljeve | Oznaka | Budi je |
|---|---|---|---|---|---|---|
| `awake` | da | da (kao danas) | da | da | – | – |
| `dormant` (uspavana) | drži teritoriju (leash), bez talasa | **ne** | **da**: igrač bira bountijem | ne, dok spava | bleda runska oznaka „Sleeping“ na jazbini | prvi udarac (bounty), ili događaj |
| `sealed` (zapečaćena) | ne | ne, nije meta | ne | ne | tamni pečat/lanci na jazbini, tooltip „Sealed“ | samo događaj (`set_lair`) |

Ovo rešava „igrač bira“ bez oslanjanja na to da heroji NE napadaju. Uspavana jazbina je nevidljiva za heroje bez bountija. Igrač otvara front tako što stavi bounty na nju.

Daleka čudovišta spavaju (SimLod). Zato akcije `spawn`, `raid_now` i `set_lair` uvek izričito bude jedinke koje stvaraju ili pokreću.

### 0.3 Markeri
Svaki događaj koji ima mesto koristi **marker**, imenovanu tačku ili oblast: `abbey`, `nest`, `barrow`, `bridge_1..3`, `caravan_in`, `caravan_out`, `route_a..c`, `ambush_*`.
- **Fiksne mape:** marker postavlja skripta mape.
- **Zona mape:** marker postavlja šablon.
- Validator u `mapgen_batch` proverava da šablon ima sve markere koje mapa traži („must markers“). Tag jazbine i marker su odvojeni, pa opatija nikad ne nosi tag `graveyard`.

### 0.4 Snimanje
Stanje okidača ide u **autosave i u suspend**, kroz jedan `scenario.save()` / `load()`. Snima se:
- okinuti događaji i flagovi;
- tajmeri `every`;
- stanja jazbina;
- ciljevi i skriveni ciljevi;
- karavan na ruti i broj tura;
- Lord u bekstvu (preostalo vreme);
- zmaj u naletu (preostalo vreme kod zamka);
- okinute HP faze bossova.

Test za svaki događaj: Save & Quit usred njega, pa nastavak.

### 0.5 Otključavanje i grana [3 | 4]
- Otključavanja i uvodne kartice prate **pređene mape**, ne redni broj mape. Kartica prikazuje samo ono što je stvarno novo. Ako je nešto već viđeno na drugoj grani, piše „already known“ ili se izostavlja.
- Tekstovi nikad ne broje („druga senka“), jer se 6 i 7 igraju bilo kojim redom.

### 0.6 Bot
Bot za autoplay mora da razume ciljeve pre balansa: bounty na karavan, bounty na bossa i bounty na uspavanu jazbinu kad cilj to traži. Bez toga merenje ne važi.

## 1. Luk kampanje

**Ton:** mračni srednji vek, mala i umorna granična zemlja, indie. Priča stoji u 2-3 rečenice na kartici pre i posle mape, u porukama tokom igre i u Chronicle-u. Poruke javlja pripovedač **Reeve Aldwin**.

**Nit:** stari kralj je pokopan u King's Rest. Otkad je umro, granica se raspada: vukovi silaze sa brda, banditi drže mostove, mrtvi ustaju. Igrač je novi gospodar koji pod Zlatnim stegom vraća zemlju. Polako se otkriva da sve bude jedan uzrok: pod kraljevim grobom spava troglavi zmaj, Bog Mother ga hrani, a Bone Abbot mu služi.

**Nagoveštaji:**
- **Mapa 5:** u opatiji je zapis „the sleeper beneath the king“.
- **Mape 6 i 7:** senka zmaja preleti preko mape („Something vast passes overhead.“). Tekst je isti na obe mape, bez brojanja.
- **Mapa 8:** zmaj se budi tek kad padne Bog Mother.

**Likovi:**
- **Bertha:** trgovkinja čiji karavani idu preko Troll Bridge. Ime je promenjeno jer je Eleanor ime Priestess heroja.
- **William:** zatočeni vitez na mapi 8, opcioni sporedni događaj. Treba mu fiksni portret u `data/hero_portraits.json` (Knight lice) i ime u listi Knight imena.
- **Reeve Aldwin:** pripovedač.

## 2. Mape

Oznake: **T** je trenutak (min:s), **→** znači okidač → akcija. Brojke su okvirne i za njih je zadužen balans. Svaka mapa ima jedan **potpisni pritisak** koji se ne ponavlja na drugim mapama.

### Mapa 1: Green Valley (lako, S, fiksna, zamak Lv1)

**Premisa:** mirna dolina u kojoj su se vukovi nakotili u dve jazbine.

**Cilj:** uništi obe vučje jazbine. Klasičan cilj, jer je ovo tutorijal.

**Opciono:** „No hero lost“, zvezdica u Chronicle-u.

**Potpis:** prvi talas kao posledica igračeve akcije.

**Događaji:**
1. T 1:30, ako nema gilde → savet „Build a Warriors' Guild to recruit heroes.“
2. Prvi vuk otkriven → savet „Place a bounty on the wolf: heroes hunt for gold.“
3. Prva jazbina otkrivena (bilo čiji vid) → poruka, a pored puta je škrinja (M3 sajt, +100 zlata). Uči da se istraživanje isplati.
4. Prva jazbina uništena → druga jazbina šalje mali talas (3 vuka), uz upozorenje 10 s ranije.

**Krivulja:** mirno → mali talas → pad druge jazbine. Traje 10-15 min.

### Mapa 2: Howling Hills (lako, S, fiksna, zamak Lv2)

**Premisa:** brda zavijaju svake noći, a sela traže da izdržiš do proleća.

**Cilj, dve pobede (bilo koja):**
- (a) preživi 18:00;
- (b) uništi sve jazbine pre toga (brža pobeda, sa bonusom u Chronicle-u).

**Potpis:** **noćni čopor**, jedan veliki talas sa svih strana.

**Događaji:**
1. Start → Dire Den je `dormant`. Boar Thicket je budan od starta, pa veprovi dolaze u prvim talasima. U 4:00 stiže savet: „Boars charge: let a Warrior take the hit.“
2. T 8:00 → „The howling grows“: Dire Den prelazi u `awake`. Ako je već uništen, ništa se ne dešava.
3. T 12:00 → **noćni čopor**: upozorenje 15 s, pa veliki talas iz svih budnih jazbina.
4. T 16:00 → poslednji talas predvodi Dire Wolf. Ide na Marketplace ako postoji, inače na zamak. Dire Wolf nastaje u Dire Den-u, a ako je on pao, na ivici mape. Savet: „Put a bounty on the Dire Wolf.“

**Uči:** odbranu, Marketplace, Ranger i Monk. Uči i da je „preživi“ pobeda.

**Krivulja:** mirno (do 8) → eskalacija → vrhunac (12-18).

### Mapa 3: Thornwood (srednje, M, šablon, zamak Lv2)

Ranije se zvala Spider Woods.

**Premisa:** banditi su se ušančili u staroj šumi i pljačkaju puteve. Šuma je drevna i spava.

**Cilj (u dva koraka):**
1. Uništi sve bandit logore (Bandit Cave i 2 manja logora).
2. Kad padne poslednji, u HUD-u se pojavljuje novi cilj: **ubij Elder Spirit-a**. Pobeda je tek kad on padne, pa pobeda i vrhunac nisu isti trenutak.

**Opciono:** uspavani gajevi (`dormant`). Bounty na gaj ga budi i otvara drugi front. Nagrada je škrinja kod gaja i zapis u Chronicle-u. Ovo je pravi izbor igrača, jer heroji uspavane gajeve sami ne napadaju.

**Potpis:** **pljačka**. Bande ne dolaze sa svih strana: dolaze po dve, kradu zlato od heroja i beže nazad u logor. Bandit koji padne vraća ukradeno.

**Događaji:**
1. Start → jedan mali gaj blizu grada je `awake`. To je garantovan uvod za Forest Spirit-a.
2. Bandit Cave otkrivena, `not_before` 6:00 (grace + 3 min) → „The outlaws know you are coming“. Od tada svakih ~3 min dve bande krenu u pljačku.
3. Poslednji bandit logor pao → preživeli banditi beže u šumu. Elitni gaj prelazi u `awake`, a iz njega izlazi **Elder Spirit** (elitni Forest Spirit, B10). Jednom napada grad, pa se vraća u gaj. Ovde se dodaje cilj iz koraka 2.

**Uči:** Monastery sa dva reda (Monk ili Priestess: prvi regrutovani ostaje, drugi odlazi), lečenje u borbi, uspavane jazbine i izbor fronta.

**Krivulja:** istraživanje → pljačke → Elder Spirit. Traje 20-25 min.

### Mapa 4: Troll Bridge (srednje, M, šablon, zamak Lv3)

**Premisa:** Berthini karavani su jedina veza sa istokom, a put ide preko reke. Trolovi drže prelaze, a wyvern lovi sa litica.

**Cilj:**
- **Odbrani karavane:** 3 ture. Pobeda je kad su **sve 3 ture rešene** i bar 2 karavana su prešla mapu.
- Poraz je kad padnu 2 karavana (ili zamak).
- Tura 3 se zato uvek odigra, osim kod poraza.
- Jazbine nisu deo cilja.

**Potpis:** **zasede na ruti**. Dok karavan ide, redovni talasi na grad su pauzirani, pa zaseda zamenjuje talas. To smanjuje skok težine.

**Mehanika karavana:**
- NPC sa HP-om, brzina kao worker. Ide od `caravan_in` (istok) do `caravan_out` (zapad) jednom od 2 varijante rute (`route_a` / `route_b`), preko mosta ili broda. Ne zaustavlja se kod zamka.
- **Bounty za čuvanje** postoji samo za karavan. Heroji prate karavan dok ne napusti mapu, biju napadače i dele nagradu.
- **Podrazumevano:** karavan čeka na ivici dok ne dobije bar jednog čuvara, najviše 90 s, pa krene sam. Poruka to kaže („Bertha's caravan waits for an escort“).
- Najava stiže 60 s ranije, sa strelicom na ivici u pravcu polaska. Nema animacije crtanja rute.
- Kad karavan napusti mapu, kraljevstvo dobija +300 / +400 / +500 zlata.

| Tura | Polazak | Zaseda |
|---|---|---|
| 1 | posle prvog redovnog talasa (talas u 5:00, tura oko 7:00) | 3 bandita kod prelaza |
| 2 | ~10 min posle ture 1 (oko 17:00) | 2 trola iz vode + wyvern sa litica |
| 3 | ~10 min posle ture 2 (oko 27:00) | **Old Troll** (elitni Cave Troll, B10, oko 4× HP) izlazi iz reke + 3 bandita |

Razmak je ~10 min, a ne 12, da mapa ostane u 18-28 min (privremeno, glavna sesija, vidi odeljak 6). Old Troll je u turi 3 uvek, ne zavisi od jazbina. Ako ga heroji ne ubiju, posle ture se vraća u reku.

**Grana [3 | 4]:** mapa ne sme da traži Priestess. Lečenje dolazi od Monk-a (mapa 2), pa je prolazna i bez mape 3.

**Testiranje:** obe rute, bot sa bountijem na karavan, zaglavljivanje na mostu i brodu, Save & Quit usred ture.

**Uči:** planiranje (kule i bounty duž rute), drugu gildu (zamak Lv3), Berserker-a i odbranu pokretne mete.

### Mapa 5: Gallows Hill (srednje, M, šablon, zamak Lv3)

**Premisa:** tri groblja na brdu ne daju mrtvima mira. Opatija iznad njih je zapečaćena ruševina.

**Cilj:** **ubij Bone Abbot-a.** Opatija je `sealed` dok sva 3 groblja ne padnu. Cilj je u HUD-u kao „???“ dok se Abbot ne pojavi.

**Potpis:** **Night of the Dead**.

**Događaji:**
1. Opatija otkrivena → „The abbey is sealed. The graves around it are not.“
2. T 5:00 → savet „The dead shrug off steel: raise a Wizard Tower, and seek holy healers.“
3. Dok groblje živi, svakih 6 min diže Wraith-a koji ide u napad.
4. T 14:00 → **Night of the Dead**: veliki talas iz svih preostalih groblja.
5. Sva 3 groblja pala → zvona, opatija prelazi u `awake`, ustaje Abbot. Prati ga jedan talas kostura na grad, a Abbot čuva opatiju. U opatiji je zapis o zmaju.

**Opciono:** Hag's Marsh. Bog Hag je i u talasima, pa je njen uvod garantovan.

**Uči:**
- Otpornost na fizičku štetu: Mage (magija), Priestess i Monk (holy).
- **Knight je tenk**, ne kontra nemrtvima.
- Pritisak vremena.

**Krivulja:** istraživanje → Night of the Dead → Abbot. Traje 25-35 min, a Mage stiže oko 12-18 min, što bot treba da izmeri.

### Mapa 6: Wolfvale (teško, L, šablon, zamak Lv3)

**Premisa:** kralj vukova vlada dolinom. Brlog mu je daleko i nepoznat.

**Cilj:** **ubij Wolf King-a.** Wolf King ne napušta brlog.

**Potpis:** **pun mesec**.

**Događaji:**
1. Start → Drowned Fen je `dormant` (močvara, izbor igrača). Mala Leech bara uz put je `awake`, pa su Drowner, Leech i Toad garantovano uvedeni, a Leech je i u talasima.
2. T 20:00 → **pun mesec**: kralj zavija iz brloga. Oblast brloga se otkriva, a sve vučje jazbine puštaju zajednički talas na grad.
3. Kod brloga su bar 3 heroja **ili** je na kralju bounty → „The pack answers its king“: živi vukovi iz doline jure da brane brlog. Grad dobija predah, a pohod je završni vrhunac. Faze bossa (prizivanje na 66% i 33%) važe.
4. T ~25:00 → senka zmaja.

**Uči:** istraživanje na L mapi, pohod družinom (deljeni bounty) i biranje trenutka za pohod.

**Krivulja:** čopori → pun mesec → pohod na brlog. Traje 35-45 min.

### Mapa 7: Stonebridge (teško, L, šablon, zamak Lv3)

**Premisa:** zemlja između dve reke. Bandit Lord naplaćuje putarinu na mostovima.

**Cilj:** **ubij Bandit Lord-a** (privremeno, glavna sesija). Bossovi su obavezni, pa zlato nije put do pobede.

**Bonus:** imaj 6000 zlata u riznici u trenutku pobede. Daje zvezdicu u Chronicle-u i nagradu za sledeću mapu, na primer +200 početnog zlata.

**Potpis:** **mostovi**. Toll Cave-ovi drže mostove, a oslobođen most donosi putarinu.

**Događaji:**
1. Toll Cave pao (svaki ponaosob) → „The toll is yours“: oslobođeni most donosi putarinu, +10 zlata na 30 s.
2. **Prvi** oslobođen most **ili** riznica na 3000 (šta pre dođe) → „The Bandit Lord comes for what is his“: Lord izlazi iz uporišta sa bandom i napada najbliži oslobođen most, pa grad. Ovim se mapa razlikuje od mape 5: boss ne izlazi posle „sve 3“.
3. Lord na 50% → beži u uporište (postojeća mehanika). Uporište je `sealed` dok je Lord živ, pa ne može da padne dok on beži. Posle 90 s se vraća u napad na grad.
4. Riznica pređe 2000 i 4000 (`once` po pragu) → bandit pljačkaši kreću na Marketplace ili zamak. Pljačkaš koji padne vraća zlato.
5. T ~22:00 → senka zmaja.

**Uči:** ekonomiju kao pritisak (bogatstvo privlači napad) i bossa koji beži i vraća se.

### Mapa 8: King's Rest (finale, L, šablon, zamak Lv3, gilde Lv4)

**Premisa:** stari kraljev grob. Močvara ga je progutala, mrtvi čuvaju kriptu, a ispod svega nešto diše.

**Cilj, redosled faza (privremeno, glavna sesija):**
1. **Ubij Bog Mother.** Gnezdo zmaja je `sealed` dok je ona živa.
2. Zmaj se budi → **ubij Three-Headed Dragon-a.** Cilj je „???“ do buđenja.

**Opciono:** King's Barrow (kripta). Kad padne, otvara se kavez sa **Williamom**, koji se pridružuje besplatno kao Knight. To je jedini kavez u demou.

**Potpis:** **buđenje zmaja**.

**Događaji:**
1. T 10:00 → senka zmaja („It stirs.“).
2. T 40:00, a Bog Mother je živa → „The swamp boils“: jedan dodatni talas iz močvarnih jazbina. Ovo je samo eskalacija; zmaj se ne budi.
3. King's Barrow pao → kavez se otvara, William izlazi i ide u zamak, uz poteru od 3 nemrtva.
4. Bog Mother ubijena → „The earth trembles beneath King's Rest“, a upozorenje stiže 20 s ranije. Gnezdo prelazi u `awake`. Zmaj leti na zamak, **ostaje 60 s od dolaska** i napada zgrade, pa se vraća u gnezdo i čuva ga. Bounty na zmaja dok je kod zamka vraća heroje kući.
5. Zmaj na 33% → „Its servants answer“: **jedan** talas iz preostalih jazbina. Na 66% je samo gubitak glave, bez talasa, da grad ne ostane bez branilaca dok je pohod daleko.

**Uči:** sve odjednom. Završni test družina: tenk, iscelitelj, strelci i mag.

**Krivulja:** Bog Mother → buđenje i nalet zmaja → završni pohod. Traje 40-50 min.

### Pregled

| # | Mapa | Glavni cilj | Potpis | Ključni okidač |
|---|---|---|---|---|
| 1 | Green Valley | uništi 2 jazbine | prvi talas kao posledica | prva jazbina pada → talas iz druge |
| 2 | Howling Hills | preživi 18 min ili očisti sve | noćni čopor | T 8 budi se Dire Den, T 12 noćni čopor |
| 3 | Thornwood | bandit logori → Elder Spirit | pljačka | poslednji logor → Elder Spirit (novi cilj) |
| 4 | Troll Bridge | 3 ture karavana, najviše 1 izgubljen | zasede na ruti | tura 3 → Old Troll |
| 5 | Gallows Hill | ubij Bone Abbot-a | Night of the Dead | 3 groblja pala → opatija se otpečati |
| 6 | Wolfvale | ubij Wolf King-a | pun mesec | 3 heroja ili bounty kod brloga → čopor brani kralja |
| 7 | Stonebridge | ubij Bandit Lord-a (bonus 6000 zlata) | mostovi | prvi most ili 3000 zlata → Lord izlazi |
| 8 | King's Rest | Bog Mother → zmaj | buđenje zmaja | Bog Mother pada → zmaj leti na zamak |

## 3. Gradivni blokovi za demo (specifikacija za agenta za mehaniku)

Svaka mapa u `info()` dobija `objectives` i `events`. Jedan `scenario.gd` ih čita, a stanje snima u autosave i suspend (0.4).

### Okidači (8)

| Okidač | Parametri |
|---|---|
| `time` | `at` (s), opciono `every` |
| `lairs_destroyed` | `tag` ili `id`, `count` (broj ili `"all"`); broji samo `awake` i uspavane koje su probuđene |
| `killed` | `id` (boss ili imenovana jedinica) |
| `hp_below` | `id`, `frac` |
| `revealed` | `marker` ili `id` (otkrio bilo ko: vid heroja ili zgrade) |
| `hero_near` | `marker`, `radius`, `min_heroes` (podrazumevano 1), ili `or_bounty_on: id` |
| `arrived` | `id`, `marker` (karavan na izlazu, William u zamku) |
| `gold_reached` | `amount` (riznica); `once` važi po pragu |

Kasnije, ne za demo: `castle_level`, `built`, `event_done`.

### Uslovi
- `once` (podrazumevano true);
- `not_before` (s);
- `if`: `lair_alive: id|tag`, `flag`, `not`.

### Akcije

| Akcija | Parametri |
|---|---|
| `say` | tekst, `style` (`banner` / `message` / `hint`), opciono pravac iz markera |
| `reveal` | `marker`, `radius` |
| `spawn` | `kind`, `count`, `level`, `at` (marker / `lair:id` / ivica), `behavior` (`raid` / `guard` / `hunt:id`), `elite` (B10: ×HP, ×šteta, skala, ime); uvek budi jedinke |
| `raid_now` | `from` (`all` / tag / id), `size`, `warn` (s), `target` (opciono, sa rezervnom metom) |
| `set_lair` | `id` ili `tag`, `state` (`awake` / `dormant` / `sealed`) |
| `spawn_boss` | `lair`, `boss_level` |
| `objective` | `add` / `done` / `fail`, `id` |
| `reward` | `gold`, `hero` (`kind`, `name`, `level`), `chronicle` |
| `caravan` | `run` (broj), `route`, `reward`; karavan javlja `arrived` / `killed` |
| `pause_raids` | `until` (`event` / s) |
| `fx` | `dragon_shadow`, `bells` (samo izgled) |
| `set` | `flag` |

### Ciljevi
- `kind`: `destroy_lairs` (`tag`/`count`), `kill` (`id`), `survive` (`time`), `caravan` (`runs`, `need`, `max_lost`).
- `any_of` / `all_of`.
- `hidden` („???“ dok ga `objective add` ne otkrije).
- `bonus` (ne utiče na pobedu).
- Spasavanje NIJE vrsta cilja; postoji samo kao opcioni događaj sa kavezom (mapa 8).

### Primer (Gallows Hill)

```gdscript
"objectives": [
	{"id": "abbot", "kind": "kill", "target": "bone_abbot", "text": "Destroy the Bone Abbot", "hidden": true},
],
"lair_states": {"abbey": "sealed"},
"events": [
	{"id": "sealed", "when": {"revealed": "abbey"}, "do": [{"say": "The abbey is sealed. The graves around it are not."}]},
	{"id": "hint", "when": {"time": {"at": 300}},
		"do": [{"say": "The dead shrug off steel: raise a Wizard Tower, and seek holy healers.", "style": "hint"}]},
	{"id": "wraiths", "when": {"time": {"at": 360, "every": 360}}, "if": {"lair_alive": "graveyard"},
		"do": [{"spawn": {"kind": "wraith", "at": "lair:graveyard", "behavior": "raid"}}]},
	{"id": "night", "when": {"time": {"at": 840}},
		"do": [{"raid_now": {"from": "graveyard", "size": 6, "warn": 12}}, {"say": "Night of the Dead!", "style": "banner"}]},
	{"id": "rise", "when": {"lairs_destroyed": {"tag": "graveyard", "count": "all"}},
		"do": [{"fx": "bells"}, {"set_lair": {"id": "abbey", "state": "awake"}},
			{"spawn_boss": {"lair": "abbey", "boss_level": 2}},
			{"raid_now": {"from": "abbey", "size": 5, "warn": 5}}, {"objective": {"add": "abbot"}},
			{"say": "The abbey bells toll. The Bone Abbot rises!", "style": "banner"}]},
],
```

**Vremena:** vremena koja je odredio korisnik (ture karavana, 18 min na mapi 2) se ne skaliraju. Ostala mogu da se skaliraju sa veličinom mape kad se mape prebace na M i L.

## 4. Novi entiteti i art (privremene slike, čekaju odobrenje korisnika)

| Šta | Mapa | Privremeno |
|---|---|---|
| Karavan (kola sa volom, 8 pravaca) | 4 | „cart“ rekvizit + worker sprite |
| Bounty za čuvanje (samo karavan) | 4 | postojeća ikona bountija u drugoj boji |
| Oznake `dormant` / `sealed` na jazbini | 2, 3, 5, 6, 8 | runski krug ili lanci kao overlay, bez novog arta jazbine |
| Kavez (William) | 8 | rekvizit ograde iz `props`, William = Knight sprite + fiksni portret |
| Elitni (Old Troll, Elder Spirit) | 3, 4 | B10 modifikator (skala, ime), bez novog arta |
| Senka zmaja | 6, 7, 8 | `CastShadow` zmaja, bez sprajta |
| Škrinje (nagrade) | 1, 3 | M3 sajt škrinje iz Faze 3 |

## 5. Rizici i napomene

- **Pratnja karavana** je najveći rizik. Podrazumevano čekanje čuvara, najviše 90 s, je deo dizajna, ne rezerva.
- **Mapa 4 i trajanje:** cilj je 18-28 min. Ako merenje pokaže više, ture se zbijaju. Korisniku treba pokazati izmereno vreme, jer je tražio „~12 min“.
- **Pobeda iz `objectives`** mora da zameni `kingdom.gd` / `main.gd` putanju „sve jazbine / 80%“ (0.1). Bez toga se pola dizajna preskače.
- **Soft-lock:**
  - zapečaćena jazbina se ne broji;
  - tag opatije ≠ `graveyard`;
  - `--probe-events` za svaku mapu proverava da se svaki cilj može ispuniti.
- **Mapa 5:** Mage stiže oko 12-18 min, a Night of the Dead je u 14:00. Bot treba da izmeri.
- **Monastery (Lv2):** Temple je spojen u Monastery (2026-11-30). Monastery regrutuje Monke i Priestesse, a prva regrutovana klasa na mapi odlučuje. Zato „svi heroji na teškim mapama“ znači da su oba reda dostupna, a igrač bira jedan.
- **Imena u kodu:** `spider_woods.gd` i PLAN tabele još pišu „Spider Woods“. Preimenovanje radi agent za mehaniku.
- **Raspodela za deljeni bounty** (krug i vreme učešća) još nije potvrđena. Mapa 6 se na nju oslanja.

## 6. Odluke (2026-11-29)

**Korisnik:**
1. Spasavanje je opcioni sporedni događaj, a oslobođeni heroj je besplatan. U demou je to samo William na mapi 8 (smanjen obim po auditu).
2. Karavani:
   - 3 ture, poraz kad padnu 2, ruta je jedna od 2-3 varijante (za demo 2);
   - karavan je SAMO na mapi 4, uz temeljno testiranje;
   - na mapi 7 karavana nema, umesto njega je putarina.
3. Wolf King ne napada grad; bossovi čuvaju staništa, samo Bandit Lord beži i napada.
4. Priču nose kartice i poruke, a pripovedač je Reeve Aldwin.
5. Spider Woods → Thornwood.
6. Mape 1-2 su fiksne, a 3-8 šabloni po zonama (M/L). Ako generator nije stabilan, sve su fiksne.

**Privremeno, glavna sesija** (korisnik je odsutan, čeka potvrdu):
1. Mapa 7: pobeda je samo ubistvo Bandit Lord-a. Zlato je bonus i jedan od dva okidača za Lordov izlazak.
2. Mapa 8: zmaj se ne budi dok je Bog Mother živa. 40:00 je samo eskalacija (jedan talas), a redosled faza ostaje.
3. Mapa 4:
   - pobeda kad su sve 3 ture rešene, uz najviše 1 izgubljen karavan;
   - tura 1 kreće posle prvog talasa;
   - razmak je ~10 min umesto ~12, da mapa stane u 18-28 min;
   - talasi su pauzirani dok karavan ide.
4. Mapa 3: pobeda je tek kad padne Elder Spirit, ne kad padne poslednji logor. Kavez na mapi 3 je izbačen.
5. Uspavane i zapečaćene jazbine kao zastavica jazbine (0.2), nezavisno od zona.
6. Katalog za demo je sveden na 8 okidača i kompaktne akcije. Izbačeni su Wolf King +1 nivo po brlogu i „tri kamena koji zavijaju“.
7. Trgovkinja je preimenovana u Bertha.
