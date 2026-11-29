# Dizajn: šta vredi iz starog predloga (backlog)

Ovo je izvod iz `GAMEPLAY-DESIGN-PROPOSAL.md` (obrisan 2026-11-29). Ostali su samo delovi koji još
nisu urađeni, a imaju vrednost. Ništa odavde se ne implementira bez dogovora sa korisnikom.
Odluke koje važe vode se u [PLAN.md](PLAN.md).

## 1. Kampanja od ~20 mapa (ideja, nije odobreno)
- **Princip:** svaka mapa donosi jednu novu stvar za igrača, jednu novu pretnju i jedan tip cilja.
  Nova stvar za igrača je odgovor na novu pretnju.
- **Tri nivoa težine:**

  | Nivo | Mape | Šta donosi |
  |---|---|---|
  | Beginner | 1-5 | uči sisteme jedan po jedan |
  | Advanced | 6-13 | rivalska naselja, rokovi, ciljevi u fazama |
  | Expert | 14-20 | veliki bosovi u fazama, preživljavanje, posebni uslovi pobede |
- **Raznoliki uslovi pobede.** Od mape 5 skoro svaka mapa ima drugačiji uslov ili dve alternativne
  pobede.
- **Mapa sveta se grana, ali red ostaje fiksan.** Sledeća mapa traži obe grane, pa je novi sadržaj
  uvek poznat kad zatreba.
- **Sporedni ciljevi** („no hero lost“, „win before day 8“) ne utiču na otključavanje.

**Ideje za mape** (imena su originalna):

| Mapa | Uvodi | Ideja |
|---|---|---|
| Riverford | kalendar dana, plen | dve pobede: uništi bandit kampove **ili** skupi 4000g do dana 10 |
| Wolfvale | relikvije | 3 Howling Stones daju Wolfstone; kad se odnesu u zamak, otvara se brlog Wolf King-a |
| Whitburg | rivalsko naselje | Outlaw Halls kradu iz riznice i šalju bande |
| King's Rest | spasavanje | Crypt Prison oslobađa 2 Priestess i otključava Temple |
| Greyfell | raspored talasa, letači | objavljen kalendar talasa po pravcima; Golden Banner nagrađuje heroje uz zastavu |
| Gallows Hill | nošenje predmeta | Dawn Lantern se nosi do 3 humke; ako nosilac padne, fenjer ostaje u kesi plena |
| Ravenscar Abbey | skriven cilj | Ossuary se otkriva tek na zamku Lv3; boss Bone Abbot |
| Stonebridge | boss u fazama | Bandit Lord napadne, pobegne, vrati se sa pojačanjem |
| Highmoor | rok | talas odmah, pa oslobodi stražarnicu do dana 8; poraz ako ona padne |
| Blackwater Fen | rizik oslobađanja | Hag Cages oslobađaju Berserker-e, ali svaki budi talas iz močvare |
| Thornmere | toranj → boss → pohod | 3 Hag Spires čine Bog Mother neranjivom |
| Emberpeak | vremenski pritisak | svako gnezdo koje živi leže novog Elder Wyvern-a |
| Hollow March | horda | 10 lair-ova odjednom; dve pobede: uništi 8 **ili** preživi 25 min |
| Shardfell | ekspedicija | 7 krhotina sa elitnim čuvarima; od njih se kuje Sunforged Spear |
| Dragon's Maw | leteći boss, relikvija | 3 Fire Altars hrane 3 glave zmaja |
| The Last Banner | finale | svi bosovi se vraćaju po rasporedu; preživi do zore **ili** ubij sve |

## 2. Gradivni blokovi za mape (da 20 mapa budu uglavnom podaci)
Novi `scenario.gd` čita podatke iz `maps/<id>.gd::info()` i pokreće blokove koji se ponovo koriste:

| Blok | Šta radi |
|---|---|
| B1 Brojač vremena | „dan“ kao jedinica vremena za rokove i raspored (bez smene dana i noći), HUD „Day 4“ |
| B2 Ciljevi | uslovi pobede i poraza sa `any_of` / `all_of` (lair-ovi, zlato do dana X, zgrada izgubljena…) |
| B3 Faze i okidači | uslov → akcije. Uslovi: day, castle_level, site_destroyed, item_delivered, boss_hp_below. Akcije: say, reveal, spawn_wave, unlock_building, spawn_heroes, set_invulnerable |
| B4 Mesto zadatka | zgrada bez rađanja sa nagradom i oznakom; pri uništenju ostavlja predmet ili okida akciju |
| B5 Predmet i nošenje | relikvija na zemlji; heroj je uzima po ličnosti, nosi je (sporiji) i predaje na cilj |
| B6 Zatvor / kavez | mesto zadatka koje oslobađa heroje i okida akciju |
| B7 Rivalska dvorana | lair sa napadom kule, krade iz riznice, šalje bande |
| B8 Faze bosa | delimično urađeno (Wolf King, Bandit Lord); proširiti na enrage i neranjivost dok stoje tornjevi |
| B9 Raspored talasa | talasi po danu i pravcu, objavljeni u HUD-u |
| B10 Elitni modifikator | bilo koji neprijatelj ×HP, ×šteta, veći sprite, ime („Troll Elder“), bez novog arta |

Ovi blokovi su i osnova za zone na velikim random mapama (Faza 3 u PLAN.md).

## 3. Roster (predlog revizije)
- **8 klasa heroja:** Warrior, Rogue, Ranger, Priestess, Mage, Knight (u njega ulazi Paladin),
  Berserker, Monk.
  - Odbačeni: Outrider (to je već odluka), Elf, Dwarf. Guard je posada kule, ne heroj.
  - Necromancer: kasnije, opciono, kao Dark Altar koji isključuje Temple.
- **Odnos prema zlatu:**

  | Odnos | Klase |
  |---|---|
  | pohlepni | Rogue, Mage |
  | umereni | Warrior, Ranger, Berserker |
  | čast | Knight |
  | ne uzimaju zlato | Priestess, Monk |
- **Neprijatelji iz Roblox-a koji se ne prave:** goblini, pauk, harpija, ork, minotaur, ogar, vampir,
  golem, demon, lič. Njihove uloge već pokrivaju postojeći: juriš ima vepar, rušenje trol, krađu
  života Ghoul, kažnjavanje strelaca Skeleton sa štitom.
- **Uloge neprijatelja:**

  | Uloga | Ko |
  |---|---|
  | roj | Wolf, Ghoul, Leech |
  | oklopljeno jezgro | Wild Boar, Skeleton |
  | strelac / caster | Bandit Archer, Forest Spirit, Wraith, Bog Hag |
  | razbijač | Cave Troll |
  | letač | Wyvern |
  | otporan na fizičku štetu | Wraith, Bone Abbot |
  | lopov | Bandit |
  | podrška | Dire Wolf, Bog Hag |
  | kontrola | Drowner, Toad |

### Matrica kontri (heroj protiv uloge neprijatelja)
`++` jak odgovor, `+` dobar, `0` neutralan, `−` slab, `−−` loš izbor.

| Heroj \ neprijatelj | Roj | Oklop | Strelac | Razbijač | Letač | Otporan fiz. | Lopov | Boss |
|---|---|---|---|---|---|---|---|---|
| Warrior | + | 0 | − | + | − | −− | + | + |
| Rogue | −− | + | ++ | − | − | − | − | + |
| Ranger | 0 | − | 0 | ++ | ++ | − | + | + |
| Priestess | − | 0 | − | 0 | + | ++ | ++ | + |
| Mage | ++ | ++ | 0 | + | + | ++ | − | 0 |
| Knight | + | + | ++ | + | − | − | ++ | + |
| Berserker | + | + | − | ++ | −− | − | 0 | ++ |
| Monk | 0 | 0 | 0 | 0 | − | + | ++ | − |
| Guard Tower | + | − | − | + | ++ | − | 0 | − |

Svaka uloga neprijatelja ima bar jedan jak odgovor, a svaka klasa ima jaku i slabu stranu. Heroji
mogu da koriste matricu za procenu opasnosti mete u `_find_bounty`.

## 4. Model stata (u diskusiji)
- **Armor:** `taken = dmg × 50 / (50 + armor)`, samo za fizičku štetu.
- **Tipovi štete:** physical, magic, holy (holy ×1.5 protiv undead); `resist.<tip>` na neprijatelju.
  Tipovi i resist su već delimično u igri.
- **Evasion:** jedan zbir sa granicom od 35%.
- **Krit:** opciono; Backstab ×3 može da ostane.
- **Indeks snage za balans:** `sqrt(efektivni_HP × DPS)`.
- Za Fazu 1 (nivoi 1-20) važi progresija iz PLAN.md, a ovaj model se usklađuje sa njom.

## 5. Ekonomija (ciljevi tempa, ideja)
- Zlato treba da kruži: nagrade idu herojima, heroji troše u gradu, a deo se vraća kroz porez.
- Ideje:
  - boss daje 50g kraljevstvu i veliku nagradu heroju;
  - porez od odmora u hramu;
  - kula košta 150g, plus 40g za svaku sledeću;
  - Rite of Return košta 40g × nivo heroja;
  - Golden Banner (zastava okupljanja) košta 100g.
- Ciljevi tempa za kampanju:

  | Nivo | Trajanje | Zlato ukupno | Heroja na kraju | Prihod od poreza |
  |---|---|---|---|---|
  | Beginner | 10-20 min | 2,5-5k | 4-9 | 5-20% |
  | Advanced | 18-28 min | 5-10k | 8-14 | 20-30% |
  | Expert | 25-40 min | 10-18k | 12-20 | 25-35% |

## 6. Šta igri još nedostaje (lista ideja)
- Rite of Return: oživljavanje u hramu za 40g × nivo; heroj gubi deo XP-a.
- Sporedni ciljevi na mapi sveta.
- Događaji: lutajući boss, karavan, pomračenje (preko okidača B3).
- Pregled aktivnih nagrada, što rešava i preklapanje zastavica nagrada.
- Moral: pad saveznika privremeno plaši heroje u blizini.
- Tax collector NPC (koncept postoji).
- Golden Banner: zastava okupljanja pred talas.
