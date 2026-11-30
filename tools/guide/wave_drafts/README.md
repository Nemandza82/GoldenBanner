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
| Howling Hills | 9 | 8 jedinki / 10 | talas 6, noćni čopor: 12 / 17 |
| Thornwood | 11 | 9 / 11 | talasi 10-11: 13 / 21-23 |
| Troll Bridge | 10 odigranih | 9 / 12 (oko 14 min) | posle ture 2 (talas 8): 11 / 21, talas 10: 14 / 26 |
| Gallows Hill | 14 | 7 / 10 | Night of the Dead (talas 7): 11 / 20, kraj: 13 / 23 |
| Wolfvale | 18 | 11 / 15 | pun mesec (talas 10): 22 / 36, kraj: 18 / 33 |
| Stonebridge | 18 | 11 / 12 | kraj: 21 / 39 (vrhunci su Lord i pljačkaši) |
| King's Rest | 20 | 11 / 15 | ravno 30-40 od talasa 10 |

Komentar po mapi je u `comment_sr` svakog JSON-a.
