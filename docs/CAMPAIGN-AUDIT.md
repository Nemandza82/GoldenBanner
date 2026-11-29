# Audit dizajna kampanje (CAMPAIGN-DESIGN.md, verzija sa odlukama od 2026-11-29)

Nezavisan pregled. Proveren je dizajn prema PLAN.md, MAPGEN-PLAN.md, DESIGN-BACKLOG.md, `scripts/maps/*.gd`,
`config.gd`, `kingdom.gd`, `hero.gd`, `zone_state.gd` i `main.gd`. Ovaj fajl ne menja ništa, samo prijavljuje.

**Ukratko:** odluke korisnika su uglavnom ugrađene: karavan je samo na mapi 4, Wolf King ne izlazi, uvedeni su
Thornwood i Reeve Aldwin. Najveći problemi su u sprezi sa postojećim kodom:
1. Pobeda je danas zakucana na „sve jazbine“, a na L zona mapama na „80% jazbina“. Zato se veći deo dizajniranih ciljeva preskače ili prerano završava.
2. Heroji sami napadaju jazbine, pa „igrač bira“ (gajevi na mapi 3, brlozi na mapi 6) nije stvarno igračev izbor.
3. Na nekoliko mapa isti okidač istovremeno završava cilj i pokreće vrhunac.

## 1. Izvodljivost uz indirektnu kontrolu

| Mapa | Problem | Zašto | Težina |
|---|---|---|---|
| 3 | „Igrač bira kad će otvoriti drugi front“ (udar na gaj budi šumu) | `hero.gd:494-497`: Warrior i ostali bez bountija sami biraju `_nearest_known_den` u aggro krugu. Gaj se udari bez igračeve odluke, a igrač nema alat da kaže „ne diraj“. | visoka |
| 6 | „Rano i teško ga je naći, a kasnije je jači“ (+1 nivo po brlogu) | Isti razlog: heroji ruše brlogove sami. Uz pravilo 80% jazbina na L mapama (`main.gd:248`) kralj je praktično uvek pun. Izbor ne postoji. | visoka |
| 4 | Pratnja karavana | Bounty za čuvanje još ne postoji u kodu. Heroji ne „vole“ pokretnu metu, a `MAX_PURSUERS` raspršuje heroje. Rezervni plan iz odeljka 5 („karavan čeka čuvara“) treba da bude podrazumevano ponašanje, ne rezerva. | visoka |
| 6 | „Heroj priđe brlogu → ceo čopor brani kralja“ | `hero_near` okine i usamljeni Rogue ili Ranger koji istražuje. Ceo čopor tada pojuri na jednog heroja, a igrač to vidi kao kaznu za istraživanje. Uslov treba da bude N heroja ili bounty na kralju. | srednja |
| 5 | „Knight protiv nemrtvih“ | Knight u `config.gd` nema holy štetu: holy imaju Priestess i Monk. Wraith ima 25% otpora na fizičku štetu, a Abbot 40%, pa Knight tu nije kontra. Lekcija je netačna. | srednja |
| 5 | „Treba Mage“ | Mage traži zamak Lv3 (300 + 600 zlata, 90 + 180 s, uslov `requires_buildings`) plus Wizard Tower (320). Uz početnih 600 zlata Mage stiže tek oko 12-18 min, a Night of the Dead je u 14:00. To je moguće, ali treba savet u igri („Raise a Wizard Tower“) i vreme mereno botom. | srednja |
| 7 | Pobeda zlatom (6000) | Igrač može da štedi i ne gradi (turtle), pa se pobeda svodi na čekanje. Talasi na 2000/4000 kradu zlato, pa prag može da se pređe više puta: `once` mora da važi po pragu. | srednja |
| 8 | „Veliki bounty na zmaja dok je kod zamka“ | Zmaj leti brzinom 70 px/s. Na L mapi (gnezdo na oko 4-5k px) do zamka mu treba 60-70 s, a „posle 60 s se vraća“ je nejasno (od buđenja ili od dolaska?). Heroji iz daljine ne stignu. Treba definisati „60 s kod zamka“. | srednja |
| 2 | Talas u 16:00 „cilja Marketplace“ | Marketplace traži zamak Lv2 i ne mora da postoji. Fali rezervna meta (zamak). | niska |
| 1 | „Jazbina otkrivena zastavicom“ | Zastavica ne otkriva maglu (PLAN); otkriva je vid heroja. Okidač `revealed` treba da znači „otkrio je bilo ko“. | niska |

## 2. Krivulja težine

| # | Ciljano trajanje (backlog) | Procena po dizajnu | Napomena |
|---|---|---|---|
| 1 | 10-20 | 10-15 | dobro |
| 2 | 10-20 | ≤18 (preživljavanje) | 3 talasa za lak nivo; talasi već rastu za +2 (`growth`) |
| 3 | 18-28 | 20-25 | otkriće pećine može da bude u 2. minutu → skok (vidi 5) |
| 4 | 18-28 | **≥31-33** (tura 3 u 30:00 + prelaz) | **skok:** najduža i najteža srednja mapa, autoplay već 4-5/8 bez karavana |
| 5 | 18-28 | 25-35 | dobro, uz zid oko Magea |
| 6-7 | 25-40 | 35-45 | L mape; vreme hodanja nije uračunato |
| 8 | 25-40 | 40-55 | zmaj se budi najkasnije u 40:00, plus pohod |

- Mapa 4 je skok unutar srednjeg nivoa, a na grani [3 | 4] igrač može da je odigra pre lakše mape 3. Predlog: 3 ture na ~9-10 min (3:30 / 13 / 22) ili prva tura posle prvog regularnog talasa, ne u 6:00 kad ima 2-3 heroja Lv1. Ovde se 12 min sudara sa odlukom korisnika („~12 min“), pa korisniku treba pokazati izmereno trajanje.
- Mapa 4, tura 1: regularni talasi kreću u 5:00 (`raids.first` 300), a tura 1 u 6:00, pa se dva prva pritiska poklapaju.
- Mapa 8, događaj 4: na 66% i 33% kreće talas iz svih jazbina dok su heroji daleko u gnezdu. To je dupli udar: grad nema branioce, a pohod se raspada. Ili jedan talas, ili samo talasi bez gubitka glave.
- „Sinhronizovani talas sa svih strana“ je vrhunac na 6 od 8 mapa (2, 3, 5, 6, 7, 8). Gubi težinu; vidi 3.

## 3. Raznovrsnost

- **Dobro:** ciljevi se zaista razlikuju (uništi / preživi / pratnja / boss posle skupa / ekonomija / dve faze).
- **Ponavljanje:** obrazac „padnu X jazbina → izađe boss“ je na mapama 4, 5, 7 i 8. Mape 5 i 7 su strukturno iste („3 jazbine → boss izlazi“). Predlog: na 7 Lord izlazi posle prvog oslobođenog mosta ili posle drugog praga zlata, ne posle „sve 3“.
- Talas „From all sides“ se ponavlja. Predlog: jedan potpis po mapi (2: noćni čopor, 5: Night of the Dead, 6: pun mesec, 8: zmaj), a na 3 i 7 drugačiji pritisak (krađa, zasede na mostovima).
- **Šta mapa uči:**
  - Mapa 2 uči Marketplace, Ranger i Monk, ali Wild Boar (iz tabele sadržaja) nema nijednu ulogu u događajima.
  - Mapa 6 „lov družinom: deljeni bounty“ zavisi od pravila podele (20 s / 600 px) koje korisnik još nije potvrdio.
  - Mapa 7 kaže „prvi letači“, a wyverni postoje od mape 4 i već su u `raids.pack` Stonebridge-a od starta. Događaj 4 je netačan i u sukobu sa podacima.
- **Narativne niti bez kraja:**
  - Mapa 6, „tri kamena koji zavijaju“: Howling Stones su ostali u backlog-u, a na mapi ih nema.
  - Mapa 7, „druga senka zmaja“: na grani [6 | 7] igrač može da igra 7 pre 6. Tekst ne sme da broji.

## 4. Raspored sadržaja

| Sadržaj | Gde po PLAN-u | U dizajnu | Problem |
|---|---|---|---|
| Warrior, Rogue | 1 | 1 | ok |
| Ranger, Monk | 2 | 2 | Monastery je u `config.gd` Lv2, a u PLAN-ovoj listi tierova Lv3. Doc nije usklađen. |
| Priestess | 3 | 3 (+ besplatna iz kaveza) | Temple je isključiv sa Monastery. „Teške mape imaju sve heroje“ ne može u jednoj partiji. Definisati da li besplatna Priestess troši mesto i da li dolazi bez Temple. |
| Berserker | 4 | 4 | ok |
| Mage, Knight | 5 | 5 | dva jaka heroja na jednoj mapi; Knight lekcija netačna (vidi 1) |
| Wild Boar | 2 | ne pominje se | samo kroz postojeći Boar Thicket |
| Forest Spirit | 3 | samo u uspavanim gajevima + događaj 4 | uvod nije garantovan (gajevi su opcioni), a događaj 4 se poklapa sa pobedom |
| Bog Hag | 5 | opcioni Hag's Marsh | uvod nije garantovan; Hag je i u `raids.pack`, pa je verovatno ok |
| Drowner, Leech, Toad | 6 | Drowned Fen se budi tek kad heroj uđe | uvod nije garantovan; ako Fen ostane uspavan, igrač ih prvi put vidi na 8. Leech je već u talasima Wolfvale-a. |
| Bossovi | 5, 6, 7, 8 | ok | Old Troll je „prvi boss koji se pojavi“ samo ako je 4 pre 5. |

- **Grana [3 | 4]:** Troll Bridge `buildings` već sadrži `temple` („maps 1-3“). Ako se 4 igra pre 3, Temple je dostupan pre uvodne kartice mape 3, a kartica „NEW HERO Priestess“ na mapi 3 je zastarela. Otključavanja treba da prate pređene mape, ne broj mape (ili intro kartica sa „već poznato“).
- **Imena:** „Eleanor“ je i trgovkinja iz priče i ime za Priestess heroja (`data/hero_portraits.json`). Regrutovana Eleanor i Eleanorin karavan na mapi 4 zbunjuju. „William“ nema portret u `hero_portraits.json`.

## 5. Robusnost okidača

| # | Rizik | Gde | Popravka |
|---|---|---|---|
| R1 | **Pobeda je zakucana.** `kingdom.gd:97` pobeđuje kad je `dens_left()==0` ili 80%, a `main.gd:248` na L zona mapama sam postavlja 80% i prepisuje tekst cilja. Na mapi 4 čišćenje jazbina pobeđuje bez karavana, mapa 3 traži i gajeve, mape 6-8 dobijaju 80% umesto „ubij bossa“, a na mapi 7 zlato ne pobeđuje. | sve | `objectives` iz `info()` moraju da zamene obe putanje; 80% samo kad mapa ne zada sopstvene ciljeve |
| R2 | **Pobeda i vrhunac na istom okidaču.** Mapa 3: „poslednji logor pao“ je i pobeda i buđenje elitnog gaja. Mapa 4: „bar 2 od 3 pređu“ znači pobedu posle ture 2, pa se tura 3 i Old Troll ne vide. | 3, 4 | mapa 3: cilj je gotov tek kad padne i Forest Spirit; mapa 4: pobeda kad su sve 3 ture rešene i ≥2 stigle |
| R3 | **Uspavano po zoni, a ne po okidaču.** `zone_state.gd` budi zonu sama po tajmeru (`wake_after` po tieru) i kad heroj uđe. Mapa 3 traži „spava dok se ne udari“, a mape 1-2 su fiksne (classic), gde `ZoneState.active()` ne radi, pa Dire Den na mapi 2 ne može da „spava“. | 2, 3, 6 | zastavica `dormant` po jazbini, nezavisna od zona; `wake_after` = ∞ za zone koje budi događaj |
| R4 | Zapečaćena opatija i gnezdo: ako `bone_abbot_abbey` nosi tag `graveyard` (`BOSS_LAIR_FOR` mapira graveyard → abbey), „sva groblja pala“ nikad ne okida → **soft-lock**. Zapečaćena jazbina ne sme da prima bounty, ne sme da broji za `dens_left()` i treba da ima vidljivu oznaku. | 5, 8 | tag se dodeljuje zasebno, test u `--probe-events` |
| R5 | Mapa 8: zmaj se budi u 40:00 dok je Bog Mother živa, pa je „faza 2“ aktivna pre faze 1. | 8 | ciljevi `all_of` (oba bossa), ne sekvenca; ili Bog Mother dobija „enrage“ umesto buđenja zmaja |
| R6 | Mapa 3, događaj 1: otkriće pećine u 2. minutu (Rogue istražuje) šalje sve bande na grad bez heroja. | 3 | `not_before` ≥ grace period + 3 min |
| R7 | Mapa 2: ako Dire Den padne pre 8:00, buđenje i Dire Wolf u 16:00 nemaju izvor. | 2 | `if lair_alive`, inače spawn na ivici |
| R8 | Mapa 7: Lord beži u uporište, a uporište padne dok beži. Gde se vraća? Postojeća faza `return_after` to ne pokriva. | 7 | uporište je zapečaćeno dok je Lord živ |
| R9 | `hero_near` i `attacked` sa SimLod-om: daleka čudovišta spavaju. Spawn zasede (mapa 4), Old Troll iz reke i povratak čopora (mapa 6) mogu da se pojave „uspavani“. | 4, 6 | akcije `spawn`/`raid_now` bude jedinke izričito |
| R10 | Save/Load: autosave na 3 min omogućava ponovno učitavanje (save-scum ture karavana). Stanje okidača mora da ide i u autosave, ne samo u suspend: tajmeri `every`, započete ture, NPC na ruti, Lord u bekstvu (90 s), zmaj u naletu (60 s), već okinute HP faze, zapečaćenost, skriveni ciljevi. | sve | jedan `scenario.save()` u oba toka + test „Save & Quit usred svakog događaja“ |
| R11 | `time × size_factor` (odeljak 5) bi promenio vrednosti koje je korisnik zaključao (12 min karavana). | 4 | skalirati samo vremena koja nisu odluke korisnika |
| R12 | Random raspored (mape 3-8): ruta karavana, `ambush_n`, `abbey`, `cage`, mostovi i `toll` moraju biti markeri šablona. Danas `troll_bridge.gd::generate` pravi jednu reku i mostove samo iz staza, bez markera i bez garancije za 2-3 rute (MAPGEN M7 nije urađen). | 3-8 | validator šablona „must markers“ u `mapgen_batch` |

## 6. Odluke korisnika: šta je još neusklađeno

- **Ispravljeno u reviziji:** karavan samo na mapi 4 (mapa 7 ima putarinu), Wolf King ne izlazi, Thornwood, Reeve Aldwin, besplatan oslobođeni heroj, mape 1-2 fiksne, M/L.
- **Ostalo:**
  - **Mapa 7, cilj (a) zlato** je u sukobu sa PLAN odlukom „Bossovi su OBAVEZNI za pobedu“ (Balans, 2026-11-29). Ili pitati korisnika, ili neka zlato bude način da Lord izađe ranije, ne pobeda.
  - **Mapa 3, cilj bez gajeva** i **mapa 4 bez jazbina** odstupaju od „sve jazbine + boss“. To je verovatno namera questova, ali treba izričito potvrditi da ciljevi po mapi menjaju opšte pravilo.
  - **Mapa 6, događaj 3** (pun mesec): talas iz svih jazbina je ok, ali „Wolf King zavija sa brda“ i otkrivanje oblasti su vizuelno blizu „napada“. Ok je, uz jasan tekst da kralj ostaje kod brloga.
  - **Mapa 3, kavez:** PLAN je spasavanje odobrio na „mapama 8 i 14“; Priestess na mapi 3 je nova pozicija. Korisnik je dao opšte „da“, ali u PLAN.md to treba upisati.
  - **„Bez početnih heroja“:** poštovano (kavez i William su quest nagrade).
  - **Odeljak 4, art:** „Karavan“ i „bounty za čuvanje“ više nisu za mapu 7 (ok). „Kavez ... mape 3, 8“ je ok.
  - **PLAN.md tabela** još piše „Spider Woods“ (2 tabele), a kod `spider_woods.gd` ime „Spider Woods“. Treba preimenovati na oba mesta (posao agenta za mehaniku).

## 7. Obim i rizik za demo

| Stavka | Rizik | Predlog |
|---|---|---|
| Karavan (NPC, rute, čuvanje, AI pratnje) | najveći, nova mehanika | zadržati (odluka korisnika), ali ruta = 2 varijante, bez zaustavljanja kod zamka, bez `route show` animacije (dovoljna strelica na ivici) |
| Sistem okidača (13 okidača, ~20 akcija) | veliki | za demo ~8 okidača: `time`, `lairs_destroyed`, `killed`, `hp_below`, `revealed`, `hero_near`, `arrived`, `gold_reached`; `castle_level`, `built`, `event_done` mogu kasnije |
| Seal/unseal + skriveni ciljevi | srednji | zadržati (5, 8 zavise od toga) |
| Kavez (3 i 8) | srednji | samo mapa 8 (William) za demo; mapa 3 ima dovoljno |
| Wolf King +1 nivo po brlogu | ne radi (vidi 1) | izbaciti; umesto toga brlog otkriva „pun mesec“ |
| Senka zmaja | nizak | ok, jeftino |
| Kola trgovca (mapa 1), relikvija (3), kesa (5) | zavisi od M3 sajtova | koristiti postojeće škrinje (M3) |
| Elitni modifikator B10 | nizak | ok |
| Bot za autoplay koji razume ciljeve | veliki; bez njega nema balansa | pre ugradnje događaja; minimalno bounty na karavan i boss |

## 8. Prioritizovane popravke

**Mora (pre implementacije):**
1. Ciljevi iz `info()` zamenjuju `dens_left()==0` i automatsko 80% (`kingdom.gd:97`, `main.gd:248`); jasno pravilo kad važi 80%. (R1)
2. Mapa 4: pobeda tek kad su sve 3 ture rešene (≥2 stigle); mapa 3: cilj obuhvata i elitni gaj/Forest Spirit iz događaja 4. (R2)
3. „Uspavanost“ kao zastavica jazbine, nezavisna od zona i tajmera, radi i na fiksnim mapama 1-2. (R3)
4. Mehanizam „heroj ne napada jazbinu bez bountija“ za uspavane jazbine, inače mapa 3 i mapa 6 ne rade. Alternativa: dizajn bez tvrdnje „igrač bira“. (1)
5. Zapečaćena jazbina: neranjiva, bez bountija, ne broji se, ima vidljivu oznaku; tag abbey ≠ graveyard. (R4)
6. Mapa 7: rešiti sukob „zlato kao pobeda“ sa „bossovi obavezni“ (pitati korisnika).
7. Stanje okidača u autosave i suspend, uz test usred svake ture i bekstva. (R10)
8. Bounty za čuvanje + „karavan čeka prvog čuvara“ kao podrazumevano ponašanje; bot ga koristi.

**Trebalo bi:**
9. Mapa 4: prva tura posle prvog talasa, a ture zbiti ako merenje pokaže >30 min (predlog korisniku uz brojke).
10. Mapa 6: izbaciti +1 nivo po brlogu; `hero_near` → „≥3 heroja ili bounty na kralju“.
11. Mapa 8: oba bossa kao `all_of`; zmaj „60 s kod zamka“; talas na samo jednoj fazi glave.
12. Mapa 5: izbaciti „Knight protiv nemrtvih“ (ili Knight dobija holy); savet za Wizard Tower.
13. `not_before` na mapi 3 (otkriće pećine) i fallback-ovi na mapi 2 (Marketplace, Dire Den mrtav). (R6, R7)
14. Otključavanja i intro kartice po pređenim mapama (grana [3 | 4]); tekstovi bez rednih brojeva („druga senka“).
15. Ukloniti „prvi letači“ na mapi 7 i wyverna iz `raids.pack` pre 15:00, ili prepraviti događaj.
16. Garantovati uvod za Forest Spirit (3) i Drowner/Leech/Toad (6): jedna mala budna jazbina ili scripted mali talas.
17. Markeri u šablonima + validator (R12).

**Lepo bi bilo:**
18. Jedan potpisni talas po mapi umesto „From all sides“ svuda.
19. Mapa 7: Lord izlazi ranije (prvi oslobođen most) da se razlikuje od mape 5.
20. Izbaciti ili ugraditi „tri kamena koji zavijaju“.
21. Preimenovati trgovkinju (ne Eleanor) ili izbaciti Eleanor iz liste Priestess imena; portret za Williama.
22. Uskladiti PLAN.md (Monastery Lv2/Lv3, Spider Woods → Thornwood, kavez na mapi 3).
