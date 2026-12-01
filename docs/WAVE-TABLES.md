# Tabele talasa (format i pravila)

Izvor istine je `info()` svake mape (ključ `"waves"`); kod: `scripts/wave_table.gd`. Mape bez
tabele (za sada random mape) koriste PRIVREMENI generator u `WaveTable._fallback_group`.
Jazbine nemaju stražu i ništa ne rađaju između talasa. Srušena jazbina odmah pušta svoju grupu
narednog talasa (iz tabele) ka gradu i posle toga ne učestvuje u talasima.

## Format
`"waves": {"first": 60, "interval": 90, "repeat_level_every": 2, "curve": "easy|medium|hard", "minutes": N, "peaks": [n], "breathers": [n], "counts_from": {ključ: n}, "list": [{ključ: [[kind, count, level], ...], "say": "baner"}, ...], "after_wake": {ključ: [redovi]}}`

- **Ključ:** id jazbine (layout `dens[i].id`, npr. `wolf_den_a`), tag (svaka jazbina sa tim
  tagom šalje istu grupu), `lair:<i>` ili marker (jazbina na tom mestu).
- **Red je ODIGRANI talas:** termin koji padne u pauzu (`pause_raids`, karavani) se preskače i
  ne troši red.
- **Kraj liste:** ponavlja se poslednji red, uz +1 nivo na svakih `repeat_level_every` ponavljanja.
- **`after_wake`:** za uspavane i zapečaćene jazbine. Red 0 je prvi talas u kom jazbina učestvuje
  posle buđenja.
- **`say`:** baner kad taj talas krene („Night of the Dead!“).
- **Događaji:** `next_wave_now` (sledeći talas kreće odmah, bez dodatnog) zamenjuje stare
  `raid_now` „dodatne talase“. `raid_now` šalje iz izabranih jazbina njihovu grupu narednog
  talasa, odnosno `"group"` ako je zadata; staro „size“ se više ne koristi.
- **check_maps:**
  - pada ako ključ ne imenuje nijednu jazbinu, ako je vrsta nepoznata ili ako vrsta jazbine nije
    u `Config.LAIRS`;
  - samo upozorava ako jazbina šalje vrstu koje nema na svojoj listi (namerno mešanje je
    dozvoljeno).

## Pravilo krive (jedno pravilo za sve mape, 2026-12-01)
Princip korisnika: teža mapa je teža zbog **strmije krive**, a ne jačih prvih talasa. Na početku
dobar i loš igrač se jedva razlikuju (malo izbora), pa su prvi talasi skoro isti na svim mapama.
Težinu nose kasniji talasi.

- **Mera:** snaga talasa u vučjim ekvivalentima, √(HP × DPS) u odnosu na vuka Lv1 (+30% HP i +25%
  štete po nivou do 10, epski nivoi kao `Monster.setup`), zbir svih jazbina koje učestvuju, sve
  žive. Kod: `WaveCurve.wolf_eq` / `group_strength` (`scripts/wave_curve.gd`).
- **Ritam:** prvi talas u 1:00, zatim na svakih 1:30 (1:00, 2:30, 4:00, 5:30, ...). Ritam nije
  ručica za balans.
- **Talas 1 (otvaranje):** isti na svim mapama, `opener` = 3 vučja ekvivalenta, jer igrač je imao
  samo minut da podigne gildu.
- **Talas n ≥ 2:** `cilj(n) = base × (1 + growth × (n − 2) + accel × (n − 2)²)` (`Config.WAVE_CURVE`):

  | Klasa | base (talas 2) | growth | accel | Mape |
  |---|---|---|---|---|
  | easy | 5,0 | 0,50 | 0 | Green Valley, Howling Hills |
  | medium | 5,5 | 0,55 | 0,008 | Thornwood, Troll Bridge, Gallows Hill |
  | hard | 5,8 | 0,60 | 0,012 | Wolfvale, Stonebridge, King's Rest |

  Primer (talas 2 / 6 / 10 / 14 / 20 / 30): easy 5 / 15 / 25 / 35 / 50 / 75; medium 5,5 / 18 / 32 / 48 /
  74 / 125; hard 5,8 / 21 / 38 / 58 / 91 / 158. Isti početak, na kraju ~1,7× (medium) i ~2,1× (hard) od easy.
- **Pojas otvaranja:** talas 1 u [2,5; 3,75], talas 2 u [5,0; 6,25] (Green Valley × 1,0–1,25).
- **Potpisni talasi i predah:** red u `"peaks"` cilja `cilj × 1,35` (noćni čopor HH 7, Night of the
  Dead GH 8, pun mesec WV 14), red u `"breathers"` posle njega `cilj × 0,8`.
- **Ko se broji:** jazbine budne od starta. Ne broje se boss jazbine, jazbine iz `lair_states`
  (uspavane, zapečaćene) i `after_wake` redovi (to je dodatak po izboru igrača ili događaju), osim
  ako `"counts_from": {ključ: talas}` kaže od kog talasa se broje (HH Dire Den od 6. talasa, 8:30,
  prvog posle buđenja u 8:00). Tag sa više jazbina broji se toliko puta (toll_cave × 3).
- **Dužina:** lista pokriva `"minutes"` mape (redova ≥ (minutes·60 − first)/interval + 1); posle
  kraja ponavlja se poslednji red uz +1 nivo na 2 talasa (prekovremeno je namerno sve teže).
  Trajanja (veće mape, duži hod): GV 15, HH 18, Thornwood 26, TB 30, GH 33, WV 45, SB 45, KR 50 min.
- **Tolerancija:** svaki talas u ±15% svog cilja, bez pada > 5% osim predaha (ili odmah posle
  vrhunca).
- **Provera:** `tools/check_maps.gd` (`_check_curve`) pada ako tabela odstupi: pojas, ±15%, pad,
  dužina, nepoznata klasa.
- **Random mape izvode iz istog pravila:** `ZoneGen._wave_table` posle raspodele (ko šalje šta)
  skalira broj jedinki svakog talasa na krivu klase `Config.WAVE_CURVE.random_class` (medium,
  `WaveCurve.fit_table`); težina mape (Easy…Extra Hard) ga zatim skalira kao i do sada.
- **Grace:** mir (`grace_period`) nikad ne traje duže od prvog talasa (`Game.grace_remaining`):
  sat talasa ne čeka mir, pa duži grace (npr. Easy) prestaje u 1:00.
- **Strelci:** mera potcenjuje daljinske jedinice (bandit archer 0,93 vuka, a ubija heroje iz
  pozadine), pa je na ključu sa više jazbina najviše 1 strelac po grupi (Stonebridge Toll Cave).

## Uspavane i zapečaćene jazbine (jedno pravilo, 2026-12-01)
- **Uspavana (dormant, „Sleeping“):** heroji je ne biraju sami, ali bounty ih šalje. Prvi udarac
  je odmah budi, a njena grupa NAREDNOG talasa (red 0 iz `after_wake`, ako ga nema red tekućeg
  talasa iz `list`) odmah izlazi i maršira kao burst ka gradu (prvo udara heroje kod jazbine):
  „<jazbina> wakes! N of its brood pour out…“. Taj red je potrošen: `after_wake` nastavlja od
  reda 1, a za glavnu listu jazbina preskače naredni talas. Posle toga učestvuje u talasima
  normalno. Događaj koji je budi po vremenu (npr. HH 8:00) proverava `lair_dormant` i ne budi je
  ponovo; `set_lair` na isto stanje ne radi ništa.
- **Zapečaćena (sealed):** ne prima štetu, nema bounty, heroji je ne biraju. Otvara je samo
  događaj (`set_lair`).
- **Srušena jazbina:** njena grupa narednog talasa izlazi iz ruševine (burst); posle toga više ne
  učestvuje u talasima.
- **Heroj nikad ne stoji kod mete bez napada:** okupljanje pred dalekom metom ne čeka ako je heroj
  već kod mete, a daljinski heroji čekaju tenka najviše 6 s po meti (COOP „lead_wait_max“).

---

**ZASTARELO (pre pravila krive, 2026-12-01):** sve ispod je istorija; brojke, vremena i dužine lista više ne važe. Važi „Pravilo krive“ gore.

Istorija: nacrti dizajnera (prebačeni u igru 2026-11-30; `comment_sr` i `estimate` su ostali samo
ovde).

# Nacrti talasa po mapi (kampanja 2-8)

Nacrti su urađeni za guide/proposals artifact. Igra ih još ne čita.

## Format
Osnova je format iz `info()`: `{"first":90,"interval":90,"repeat_level_every":2,"list":[{ključ: [[kind,count,level],...]}, ...]}`.

**Ključ:**
- `<tag>_<n>` (marker iz šablona, npr. `graveyard_2`) znači tačno ta jazbina.
- Goli `tag` znači svaku jazbinu sa tim tagom, sa istom grupom (`toll_cave` ×3, `swamp` ×2).

**Dodaci formatu, koje ugrađuje agent za mehaniku:**
- **`after_wake`:** `{tag: [grupa po talasu od buđenja, ...]}` za uspavane i zapečaćene jazbine. Red 0 je prvi talas posle buđenja. Kad se lista potroši, ponavlja se poslednji red uz +1 nivo na 2 talasa, isto kao glavna lista.
- **Troll Bridge:** indeks u `list` je ODIGRANI talas. Termin pauziran zbog karavana (`pause_raids`) ne troši red.
- **`comment_sr`** i **`estimate`** su samo za vodič. `estimate` je po talasu [jedinki, vučjih ekvivalenata], uz pretpostavku da su sve jazbine žive. Vučji ekvivalent je √(HP×DPS) u odnosu na vuka Lv1, sa MONSTER_LEVEL +30% HP i +25% štete po nivou.

**Poređenje sa Green Valley modelom:** 5 / 6 / 8 / 12 / 14 / 17 / 21 vučjih ekvivalenata u talasima 1-7.

## Predlozi za događaje (da se pritisak ne duplira)
- **Potpisni talasi su redovi tabele:** noćni čopor (HH 6), Night of the Dead (GH 7), pun mesec (WV 10). Događaji ne treba da prave dodatni `raid_now`.
- **King's Rest:** „swamp boils“ i talas na 33% zmaja treba da pozovu SLEDEĆI talas ranije (`advance_wave`), a ne da prave novi.
- **Gallows Hill:** „Wraith svakih 6 min“ je ugrađen u tabelu (talasi 3, 6, 9, 12) i događaj može da se izbaci.
- **Thornwood:** pljačka znači da bandit grupe iz tabele dobijaju ponašanje „krađa“ od otkrića pećine. Nema dodatnih bandi.

## Greške u podacima (van ovog zadatka, za agenta za mehaniku)
`troll_cave` i `dire_den` nisu ključevi u `Config.LAIRS`. Jazbina bez `enemies` zato pada na „lair“ i rađa samo vukove. To pogađa troll cave na Stonebridge-u, dire den na Wolfvale-u i dire den na King's Rest-u. Tabele pretpostavljaju trolove sa banditima, odnosno vukove sa Dire Wolf-om.

## Krivulje (vučji ekvivalenti po talasu, sve jazbine žive)
**Od 2026-12-01 talasi idu na 1:30 (bilo 2:00) na svim mapama; liste su iste.** Talas n stiže u n × 1:30 (5. u 7:30, 6. u 9:00, 7. u 10:30, 10. u 15:00). U istom vremenu mape stane više talasa; posle kraja liste ponavlja se poslednji red uz +1 nivo na svaka 2 talasa. Vremena ispod su preračunata.

| Mapa | Talasi u listi | Talas 5 (7:30) | Vrhunac |
|---|---|---|---|
| Howling Hills | 9 | 11 jedinki / 16 | talas 9: 14 / 30; noćni čopor (talas 6): 13 / 22. Dire Den spava do 8:00, pa su talasi 1-5 (do 7:30) bez njega; prvi put šalje u 6. talasu (9:00, noćni čopor). Talasi 1-3: 6 / 6, 6 / 7,3, 7 / 9,5 (oko 120% GV) |
| Thornwood | 11 | 9 / 11 | talasi 10-11: 13 / 21-23 |
| Troll Bridge | 10 odigranih | 9 / 12 | posle ture 2 (talas 8): 11 / 21, talas 10: 14 / 26 |
| Gallows Hill | 14 | 7 / 10 | Night of the Dead (talas 7): 11 / 20, kraj: 13 / 23 |
| Wolfvale | 18 | 11 / 15 | pun mesec (talas 10): 22 / 36, kraj: 18 / 33 |
| Stonebridge | 18 | 11 / 12 | kraj: 21 / 39 (vrhunci su Lord i pljačkaši) |
| King's Rest | 20 | 11 / 15 | ravno 30-40 od talasa 10 |

Komentar po mapi je u `comment_sr` svakog JSON-a.


## Komentari dizajnera po mapi (iz nacrta)

### gallows_hill
Srednje, 25-35 min; lista ima 14 talasa (do 21:00 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa. graveyard_1 = Old Graveyard (kosturi + ghoul), _2 = srednje groblje (kosturi + wraith), _3 = Crypt of Whispers (ghoul + wraith); redosled _n proveriti prema redosledu postavljanja. Wraith-ovi dolaze u talasima 3, 6, 9 i 12 (svakih 4:30), pa događaj 'Wraith svakih 6 min' može da se izbaci. Potpisni Night of the Dead je 7. talas (10:30) i najjači je u prvoj polovini; posle njega dolazi namerni pad (8), da igrač stigne do groblja. Hag's Marsh ostaje na Lv1 (uvod za Bog Hag). Opatija šalje tek kad se otpečati (after_wake); njen prvi red zamenjuje raid_now iz događaja 5.

### howling_hills
Lako, 18 min; lista ima 9 talasa (do 13:30 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa (12. talas stiže u 18:00, kad je pobeda). Tabela je prepravljena 2026-12-01 na oko 120% Green Valley-ja po talasu u vučjim ekvivalentima (stari prvi talasi, oko 140%, bili su prejaki). Vepar ulazi od 2. talasa. Dire Den je sada kolona glavne liste, bez after_wake redova: spava do 8:00 (ili dok ga heroji ne napadnu), a posle buđenja šalje svoju kolonu TEKUĆEG talasa (na 1:30 prvi put u 6. talasu, 9:00), otprilike koliko i grupa svake druge jazbine (after_wake redovi su brojali od buđenja i ispadali iz koraka). Vrhunac je potpisni noćni čopor u 6. talasu (9:00), kad šalju sve tri jazbine.

### kings_rest
Finale L, 40-50 min; lista ima 20 talasa (do 30:00 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa. 'swamp' važi za obe močvare (fen_w i ona u zoni Bog Mother). Bog Mother i zmaj čuvaju staništa: bog_mother ne šalje ništa, a gnezdo šalje samo posle buđenja (after_wake, wyvern na svaki drugi talas). Svaka porodica je prisutna od početka, ali sa po 1 jedinkom; trolovi od 8. talasa, wyvern od 7. Ravna, duga krivulja bez potpisnog talasa u tabeli, jer su potpis događaji: 'swamp boils' u 40:00 i talas na 33% zmaja. Ti događaji treba da POZOVU sledeći talas ranije (advance_wave), ne da prave dodatni, da grad ne dobije dupli udar dok je pohod daleko. Napomena za podatke: dire_den nema 'enemies' i lair 'dire_den' ne postoji u Config.LAIRS (danas rađa samo vukove); tabela pretpostavlja vukove + Dire Wolf-a.

### spider_woods
Srednje, 20-25 min; lista ima 11 talasa (do 16:30 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa. Bandit logori nose pritisak, a mali budni gaj (grove_near) garantuje uvod za Forest Spirit-a. Uspavani gajevi šalju tek kad ih igrač probudi bountijem (after_wake, po jedan red po talasu od buđenja). Talas 5 (7:30) ima 7 jedinki, oko 11 vučjih ekvivalenata, ispod granice gde su srednje mape pucale. Krivulja raste glatko do 9-11 (13:30-16:30). Kad padne poslednji logor, bandit pritisak nestaje, a ostaje Elder Grove (after_wake) plus Elder Spirit iz događaja. Predlog: pljačka (događaj 2) više ne pravi dodatne bande, nego bandit grupe iz tabele dobijaju ponašanje 'krađa' od otkrića pećine, da se pritisak ne duplira.

### stonebridge
Teško L, 35-45 min; lista ima 18 talasa (do 27:00 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa. 'toll_cave' važi za svaku od tri Toll Cave, svaka šalje istu grupu. Uporište je zapečaćeno dok je Lord živ i ne šalje ništa; Lordov izlazak sa bandom i pljačkaši na 2000 i 4000 zlata su događaji. Zato je tabela umerenija od Wolfvale-a, a vrhunci su ti događaji, ne talasi. Trolovi ulaze od 7. talasa (10:30), wyvern od 7. pa na svaki 2-3 talasa. Potpis su mostovi: svaka pala Toll Cave pošalje još jednu (oslobađajuću) grupu u sledeći talas, pa ništa. Igrač zato oseti olakšanje na tom pravcu i dobije putarinu. Napomena za podatke: troll_cave na ovoj mapi nema 'enemies', pa bi danas rađao vukove (lair 'troll_cave' ne postoji u Config.LAIRS); tabela pretpostavlja trolove i bandite.

### troll_bridge
Srednje, zamak Lv3, oko 28 min. Talasi su pauzirani dok karavan ide (pause_raids). Na 1:30 pre ture 1 (7:00) idu 4 talasa, između tura po oko 6, pa se lista od 10 redova potroši pre ture 3 i dalje se ponavlja poslednji red (+1 nivo na 2 talasa). Raspodela ispod je pisana za 2:00. Indeks u listi = ODIGRANI talas (pauzirani termin ne troši red): 1-3 pre ture 1, 4-6 između tura 1 i 2, 7-9 između tura 2 i 3, 10 posle. Trolovi ulaze tek od 5. odigranog talasa (posle ture 1), wyvern od 6. Vrhunac je posle ture 2 (talasi 8-9), a tura 3 ima svoj vrhunac (Old Troll + zaseda), pa je talas 10 tek malo jači. Pre ture 1 (do 6:00) je najviše oko 8 vučjih ekvivalenata, jer igrač ima 2-3 heroja Lv1.

### wolfvale
Teško L, 35-45 min; lista ima 18 talasa (do 27:00 na 1:30), posle toga ponavljanje uz +1 nivo na 2 talasa. Šest budnih jazbina, pa svaka počinje sa 1 jedinkom. Leech Pool (uz kapiju, Lv1) garantuje uvod za močvaru. Drowned Fen spava i šalje tek posle buđenja (after_wake). Wolf King-ov brlog ne šalje ništa (boss čuva stanište). Potpisni pun mesec je 10. talas (15:00; događaj punog meseca je i dalje u 20:00): sve vučje jazbine šalju dvostruku grupu sa Dire Wolf-ovima, a močvara tada ćuti. To je vrhunac kod kuće, pa sledi namerni pad (11) za pohod. Događaj 2 (raid_now na punom mesecu) treba da bude ovaj red tabele, ne dodatni talas. Dalje krivulja raste sporo, a stvarni pritisak opada kako igrač ruši brloge.
