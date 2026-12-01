# Tabele talasa (format i pravila)

Izvor istine je `info()` svake mape (ključ `"waves"`); kod: `scripts/wave_table.gd`. Mape bez
tabele (za sada random mape) koriste PRIVREMENI generator u `WaveTable._fallback_group`.
Jazbine nemaju stražu i ništa ne rađaju između talasa. Srušena jazbina odmah pušta svoju grupu
narednog talasa (iz tabele) ka gradu i posle toga ne učestvuje u talasima.

## Format
`"waves": {"first": 120, "interval": 120, "repeat_level_every": 2, "list": [{ključ: [[kind, count, level], ...], "say": "baner"}, ...], "after_wake": {ključ: [redovi]}}`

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

Istorija: nacrti dizajnera (prebačeni u igru 2026-11-30; `comment_sr` i `estimate` su ostali samo
ovde).

# Nacrti talasa po mapi (kampanja 2-8)

Nacrti su urađeni za guide/proposals artifact. Igra ih još ne čita.

## Format
Osnova je format iz `info()`: `{"first":120,"interval":120,"repeat_level_every":2,"list":[{ključ: [[kind,count,level],...]}, ...]}`.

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
| Mapa | Talasi | 10 min (talas 5) | Vrhunac |
|---|---|---|---|
| Howling Hills | 9 | 11 jedinki / 16 | talas 9: 14 / 30; noćni čopor (talas 6): 13 / 22. Dire Den spava do 8:00, pa su talasi 1-3 bez njega: 6 / 6, 6 / 7,3, 7 / 9,5 (oko 120% GV) |
| Thornwood | 11 | 9 / 11 | talasi 10-11: 13 / 21-23 |
| Troll Bridge | 10 odigranih | 9 / 12 (oko 14 min) | posle ture 2 (talas 8): 11 / 21, talas 10: 14 / 26 |
| Gallows Hill | 14 | 7 / 10 | Night of the Dead (talas 7): 11 / 20, kraj: 13 / 23 |
| Wolfvale | 18 | 11 / 15 | pun mesec (talas 10): 22 / 36, kraj: 18 / 33 |
| Stonebridge | 18 | 11 / 12 | kraj: 21 / 39 (vrhunci su Lord i pljačkaši) |
| King's Rest | 20 | 11 / 15 | ravno 30-40 od talasa 10 |

Komentar po mapi je u `comment_sr` svakog JSON-a.


## Komentari dizajnera po mapi (iz nacrta)

### gallows_hill
Srednje, 25-35 min = 14 talasa. graveyard_1 = Old Graveyard (kosturi + ghoul), _2 = srednje groblje (kosturi + wraith), _3 = Crypt of Whispers (ghoul + wraith); redosled _n proveriti prema redosledu postavljanja. Wraith-ovi dolaze u talasima 3, 6, 9 i 12 (svakih 6 min), pa događaj 'Wraith svakih 6 min' može da se izbaci. Potpisni Night of the Dead je 7. talas (14:00) i najjači je u prvoj polovini; posle njega dolazi namerni pad (8), da igrač stigne do groblja. Hag's Marsh ostaje na Lv1 (uvod za Bog Hag). Opatija šalje tek kad se otpečati (after_wake); njen prvi red zamenjuje raid_now iz događaja 5.

### howling_hills
Lako, 18 min = 9 talasa (8 se stvarno odigra pre pobede u 18:00). Tabela je prepravljena 2026-12-01 na oko 120% Green Valley-ja po talasu u vučjim ekvivalentima (stari prvi talasi, oko 140%, bili su prejaki). Vepar ulazi od 2. talasa. Dire Den je sada kolona glavne liste, bez after_wake redova: spava do 8:00 (ili dok ga heroji ne napadnu), a posle buđenja šalje svoju kolonu TEKUĆEG talasa, otprilike koliko i grupa svake druge jazbine (after_wake redovi su brojali od buđenja i ispadali iz koraka). Vrhunac je potpisni noćni čopor u 6. talasu (12:00), kad šalju sve tri jazbine.

### kings_rest
Finale L, 40-50 min = 20 talasa. 'swamp' važi za obe močvare (fen_w i ona u zoni Bog Mother). Bog Mother i zmaj čuvaju staništa: bog_mother ne šalje ništa, a gnezdo šalje samo posle buđenja (after_wake, wyvern na svaki drugi talas). Svaka porodica je prisutna od početka, ali sa po 1 jedinkom; trolovi od 8. talasa, wyvern od 7. Ravna, duga krivulja bez potpisnog talasa u tabeli, jer su potpis događaji: 'swamp boils' u 40:00 i talas na 33% zmaja. Ti događaji treba da POZOVU sledeći talas ranije (advance_wave), ne da prave dodatni, da grad ne dobije dupli udar dok je pohod daleko. Napomena za podatke: dire_den nema 'enemies' i lair 'dire_den' ne postoji u Config.LAIRS (danas rađa samo vukove); tabela pretpostavlja vukove + Dire Wolf-a.

### spider_woods
Srednje, 20-25 min = 11 talasa. Bandit logori nose pritisak, a mali budni gaj (grove_near) garantuje uvod za Forest Spirit-a. Uspavani gajevi šalju tek kad ih igrač probudi bountijem (after_wake, po jedan red po talasu od buđenja). Talas 5 (10:00) ima 7 jedinki, oko 11 vučjih ekvivalenata, ispod granice gde su srednje mape pucale. Krivulja raste glatko do 9-11 (18-22 min). Kad padne poslednji logor, bandit pritisak nestaje, a ostaje Elder Grove (after_wake) plus Elder Spirit iz događaja. Predlog: pljačka (događaj 2) više ne pravi dodatne bande, nego bandit grupe iz tabele dobijaju ponašanje 'krađa' od otkrića pećine, da se pritisak ne duplira.

### stonebridge
Teško L, 35-45 min = 18 talasa. 'toll_cave' važi za svaku od tri Toll Cave, svaka šalje istu grupu. Uporište je zapečaćeno dok je Lord živ i ne šalje ništa; Lordov izlazak sa bandom i pljačkaši na 2000 i 4000 zlata su događaji. Zato je tabela umerenija od Wolfvale-a, a vrhunci su ti događaji, ne talasi. Trolovi ulaze od 7. talasa (14:00), wyvern od 7. pa na svaki 2-3 talasa. Potpis su mostovi: svaka pala Toll Cave pošalje još jednu (oslobađajuću) grupu u sledeći talas, pa ništa. Igrač zato oseti olakšanje na tom pravcu i dobije putarinu. Napomena za podatke: troll_cave na ovoj mapi nema 'enemies', pa bi danas rađao vukove (lair 'troll_cave' ne postoji u Config.LAIRS); tabela pretpostavlja trolove i bandite.

### troll_bridge
Srednje, zamak Lv3, oko 28 min. Talasi su pauzirani dok karavan ide (pause_raids), pa se odigra oko 9-10 talasa. Indeks u listi = ODIGRANI talas (pauzirani termin ne troši red): 1-3 pre ture 1, 4-6 između tura 1 i 2, 7-9 između tura 2 i 3, 10 posle. Trolovi ulaze tek od 5. odigranog talasa (posle ture 1), wyvern od 6. Vrhunac je posle ture 2 (talasi 8-9), a tura 3 ima svoj vrhunac (Old Troll + zaseda), pa je talas 10 tek malo jači. Pre ture 1 (6:00) je najviše oko 8 vučjih ekvivalenata, jer igrač ima 2-3 heroja Lv1.

### wolfvale
Teško L, 35-45 min = 18 talasa (posle toga ponavljanje uz +1 nivo na 2 talasa). Šest budnih jazbina, pa svaka počinje sa 1 jedinkom. Leech Pool (uz kapiju, Lv1) garantuje uvod za močvaru. Drowned Fen spava i šalje tek posle buđenja (after_wake). Wolf King-ov brlog ne šalje ništa (boss čuva stanište). Potpisni pun mesec je 10. talas (20:00): sve vučje jazbine šalju dvostruku grupu sa Dire Wolf-ovima, a močvara tada ćuti. To je vrhunac kod kuće, pa sledi namerni pad (11) za pohod. Događaj 2 (raid_now na punom mesecu) treba da bude ovaj red tabele, ne dodatni talas. Dalje krivulja raste sporo, a stvarni pritisak opada kako igrač ruši brloge.
