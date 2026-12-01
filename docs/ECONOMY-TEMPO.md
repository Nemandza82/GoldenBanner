# Ekonomski tempo po mapi kampanje (2026-12-01)

Pitanje: kada ono što mapa UVODI (nova zgrada, nivo zamka, nova klasa heroja) postaje realno
dostupno, u odnosu na dužinu mape. Cilj (odobrio korisnik): novo treba da bude upotrebljivo bar
~1/3 igre.

Izvor: bot partije (`tools/tests/bot_batch.py`, zapis `GameRecord`), po 3 partije po mapi i stilu.
Za svaku novu stvar: **dozvoljeno** (pravila/nivo zamka dozvoljavaju), **plativo** (dozvoljeno i
zlato je tu), **izgrađeno/regrutovano**, i **% igre posle** = deo te partije koji je ostao kad je
stvar bila gotova (medijana po partijama). Vremena su igračko vreme (m:ss), medijana.

Dva stila bota:
- `default` = stari balans bot: prvo vojska (gilda, taverna, pa prodavnice po broju heroja),
  zamak kad stigne. Tako je bot do sada merio.
- `human` = "kao korisnik": zamak čim pravila dozvole (prvo gradi samo ono što zamak traži),
  zatim sve što mapa uvodi čim sme (štedi za to), bounty na jazbine.

Ekonomija (Config, nepromenjeno): početno zlato 550 na svim mapama, zamak 3 / 4 / 5 g/s
(Lv1/2/3), Lv2 300 g (2 zgrade), Lv3 600 g (4 zgrade + gilda Lv2); zgrade 150-380 g.

**Napomena o merenju:** ove partije su odigrane PRE odluke "talasi na 90 s" (bile su na 120 s).
Ponoviti posle promene: `python -X utf8 tools/tests/bot_batch.py --maps ... --styles default,human --games 3`.

## Rezultati (pobede i pali heroji)

| mapa / stil | partije | pobede | trajanje pobede | pali min/pros/max | pali u pobedama | max nivo heroja | oznaka |
| --- | --- | --- | --- | --- | --- | --- | --- |
| green_valley / default | 3 | 3/3 | 11:31 | 0/0.0/0 | 0.0 | 6.0 | PRELAKO |
| green_valley / human | 3 | 3/3 | 13:52 | 0/1.7/3 | 1.7 | 6.0 |  |
| howling_hills / default | 3 | 3/3 | 15:52 | 0/4.7/7 | 4.7 | 5.3 |  |
| howling_hills / human | 3 | 3/3 | 17:18 | 1/2.3/4 | 2.3 | 5.7 |  |
| spider_woods / default | 3 | 2/3 | 13:38 | 0/5.3/14 | 1.0 | 5.3 |  |
| spider_woods / human | 3 | 3/3 | 17:27 | 1/3.7/6 | 3.7 | 5.7 |  |
| troll_bridge / default | 3 | 2/3 | 30:30 | 2/9.0/16 | 5.5 | 6.3 |  |
| troll_bridge / human | 3 | 3/3 | 30:30 | 1/2.0/3 | 2.0 | 7.0 |  |

## Tempo novog (medijana)

| mapa | novo | stil | dozvoljeno | plativo | izgrađeno | % igre posle |
| --- | --- | --- | --- | --- | --- | --- |
| Green Valley (~12-14 min) | zamak Lv2 | default | 2:08 | 7:38 | 8:15 | 28% |
| | | human | 0:42 | 2:28 | 3:06 | 77% |
| | Marketplace (zamak Lv2) | default | 8:15 | 11:21 | 11:42 | 6% (1/3 partija) |
| | | human | 3:06 | 6:15 | 7:18 | 48% |
| | Blacksmith | default / human | 0:01 | 0:01 | 6:42 | 41% / 52% |
| | Guard Tower | default / human | 0:01 | 0:01 | 7:07 / 5:45 | 38% / 59% |
| | Rogue (taverna) | default / human | 2:08 / 0:42 | | 2:39 / 3:43 | 77% / 73% |
| Howling Hills (~16-17 min) | Rangers' Guild (zamak Lv2) | default | 10:17 | 11:46 | 12:18 | 22% (2/3) |
| | | human | 3:12 | 6:04 | 6:33 | 63% |
| | Monastery (zamak Lv2) | default | 10:17 | 11:42 | nikad | 0% (0/3) |
| | | human | 3:12 | 5:56 | 8:48 | 49% |
| | Ranger | default / human | | | 12:42 / 6:53 | 19% / 61% |
| | Monk / Priestess | human | 8:48 | 8:48 | 9:04 (monk) | 48% |
| Thornwood (~14-17 min) | (nema nove zgrade; zamak Lv2) | default / human | | | 9:38 / 1:21 | 29% / 92% |
| Troll Bridge (~30 min) | zamak Lv3 | default | 21:07 | 21:40 | 22:48 | 25% (2/3) |
| | | human | 8:42 | 10:01 | 11:24 | 63% |
| | Berserkers' Guild (zamak Lv3) | default | 22:48 | 23:00 | 23:44 | 22% (2/3) |
| | | human | 11:24 | 13:02 | 13:40 | 55% |
| | Berserker | default / human | | | 24:08 / 15:51 | 21% / 48% |

## Zaključak

1. **Ekonomija nije uzrok.** Kad se igra kao korisnik (zamak odmah), sve što GV, HH i TB uvode
   upotrebljivo je 48-82% igre, iznad cilja od 1/3. Početnih 550 g plaća gildu + tavernu, a zamak
   Lv2 (300 g) je plativ posle ~0:45 (SW/TB) do ~2:30 (GV/HH, kad se prvo regrutuju 2-3 heroja).
2. **Stari bot je merio pogrešno.** "Prvo vojska" diže zamak tek u 8.-12. minutu, pa Marketplace
   (GV), Rangers' Guild i Monastery (HH) i Berserkers (TB) dolaze u poslednjoj petini igre ili
   nikad. Brojevi balansa sa starim botom potcenjuju šta igrač ima. Od sada balans meriti sa
   `--bot-style=human` (i `default` kao kontrola "neveštog" igrača).
3. Sa human stilom GV više nije "prelako" (0-3 pala, ranije 0), HH 1-4, SW 1-6, TB 1-3: ciljni
   osećaj "pobeda sa par palih" na lakšim mapama.

## Ostale mape (Gallows Hill, Wolfvale, Stonebridge, King's Rest) — tempo se ne može izmeriti

Mereno POSLE odluke "talasi na 90 s" (i sa trenutnim izmenama drugih agenata). Bot gubi sve:

| mapa | stil | pobede | poraz u | pali (po partiji) | ubice |
| --- | --- | --- | --- | --- | --- |
| Gallows Hill | human | 0/4 | 7:17-9:04 | 11-15 | skeleton, wraith, ghoul, bog hag |
| Gallows Hill | default | 0/1 | 6:49 | — | — |
| Wolfvale | human | 0/4 | 10:26-26:05 | 9-19 | wolf, toad, dire wolf |
| Stonebridge | human | 0/4 | 4:02-9:35 | 13 | bandit archer (11 od 13) |
| King's Rest | human | 0/2 | 9:26-11:13 | — | — |

Šta se vidi u zapisima (GH, human): zamak Lv2 u 1:21, prvi heroj u 1:36, ukupno 2 zgrade i
najviše 8 heroja, max nivo heroja 2; prve smrti 2:30, masovne u 5:40-6:30 (talasi 3-4). Grad padne
pre nego što bilo šta što mapa uvodi (Wizard Tower, Knights, Mage/Knight) postane dozvoljeno
(traže zamak Lv3). Zato za ove mape nema tempo tabele: prvo težina (talasi/rani pritisak), pa tempo.
Napomena za mehaniku: i "default" bot gubi GH (kao što je javio agent mehanike).

## Predlozi (za odobrenje; ništa nije menjano)

| # | šta | od -> do | zašto |
| --- | --- | --- | --- |
| E1 | Cene zgrada, prihod zamka, dužina GV/HH/SW/TB | bez promene | cilj 1/3 ispunjen kad se zamak digne rano (48-82%). |
| E2 | Podsetnik igraču kad zamak Lv2 postane dozvoljen (poruka "Castle can be upgraded: opens X, Y") | nema -> poruka jednom | jedina razlika između 6% i 48% za Marketplace je da li igrač zna da digne zamak; nov igrač će igrati kao `default` bot. |
| E3 | Balans izveštaji | `default` bot -> `human` bot (+ `default` kao kontrola) | default bot ne gradi Monastery i kasni sa zamkom 6-10 min; nije "kao korisnik". |
| E5 | GH / Wolfvale / Stonebridge / King's Rest posle talasa na 90 s | proveriti težinu pre tempa | bot (oba stila) gubi sve 4 mape za 4-11 min, sa 9-19 palih; Stonebridge: bandit archer ubija 11 od 13. Učestalost talasa ostaje (odluka korisnika); predlog: slabiji prvi 3-4 talasa u tabelama tih mapa (broj/nivo, npr. -25%) ili startni heroj (`starting_heroes`), posebno bandit archer na Stonebridge-u; pa ponovo izmeriti. |
| E4 | Ako se ipak želi da i "vojska prvo" igrač stigne nove zgrade: zamak Lv2 300 -> 250 g | opciono | default bot bi zamak imao ~1 min ranije (procena iz prihoda 3 g/s); ne rešava Monastery/HH. Ne preporučujem pre podataka iz play loga. |

Sledeći korak: kad korisnik odigra par mapa, `python -X utf8 tools/tests/playlog_report.py --bot <rezultati>`
pokazuje njegove stvarne trenutke (zamak, nove zgrade) pored bota; tek tada odlučiti o E2/E4.

## Dodatak: zašto je Howling Hills postao teži (A/B, 2026-12-01)

Metod: snimak projekta (stanje 2026-12-01 popodne, talasi još na 120 s), 4 partije `default` bota
po varijanti (play seed 200-203), u svakoj varijanti vraćena JEDNA skorašnja promena
(`tools/tests/ab_runs.py`; pravi projekat nije diran).

| varijanta (šta je vraćeno) | pobede | pali min/pros/max | minuti smrti (broj) | ubice |
| --- | --- | --- | --- | --- |
| base (današnje stanje) | 3/4 | 3/7.5/10 | 6-17, vrh u 8. (8) i 12-14. | wolf 17, boar 8, dire wolf 5 |
| **raider_aggro**: napadači talasa skreću na heroje tek na 45 px, heroj ih ne "otkači" sa zgrade odmah | **4/4** | **0/1.0/2** | 8, 11, 12, 13 (po 1) | wolf 2, boar 2 |
| tower_prio: kule nisu prioritet (3.0 -> 1.0) | 3/4 | 0/3.2/8 | 8-13 | boar 6, wolf 5 |
| income: zamak 3/5/8 umesto 3/4/5 | 4/4 | 2/6.0/9 | 4-16 | wolf 12 |
| waves: stara HH tabela talasa | 0/4 | 4/7.2/12 | 2-14 | wolf 12, dire wolf 9 |
| size: HH na S umesto M | 4/4 | 1/4.5/7 | vrh u 8. (12) | boar 8 |
| gold: početno 480 umesto 550 | 2/4 | 3/7.2/12 | 8, 12-13 | wolf 15 |

Zaključak: glavni uzrok je **"raiders target heroes first"** (monster.gd: raider koristi pun aggro
umesto RAIDER_AGGRO 45 px + hitno skretanje na heroja). Kad se samo to vrati, pali padaju sa 7.5 na
1.0 po partiji. Drugi po uticaju su kule kao prioritet (7.5 -> 3.2, uz veliki rasip). Prihod, veličina
mape i početno zlato ne objašnjavaju skok; stara tabela talasa je bila još teža (nije uzrok).
Napomena: 4 partije po varijanti; rasip je veliki (base 3-10 palih), ali razlika raider_aggro je
jasna (max 2 prema min 3).

Predlozi (za odobrenje):
- H1: napadači talasa skreću na heroja na srednjem dometu: `aggro` raidera pun -> npr. 0.5 x aggro
  (ili RAIDER_AGGRO 45 -> ~90 px), a "hitno skretanje" sa zgrade na heroja samo kad je heroj taj koji
  ih udara. Cilj: zadržati korisnikov zahtev (ne prolaze pored heroja) bez pokolja. Izmeriti sa
  `ab_runs.py` (dodati varijantu) i `--bot-style=human`.
- H2: MONSTER_TOWER_PRIORITY 3.0 -> 2.0, tek posle H1 (da se ne mešaju uzroci).
