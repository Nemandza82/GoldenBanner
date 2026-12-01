# Audit bagova (2026-12-01, samo čitanje)

Linije važe za radnu kopiju na kraju audita (paralelno su se menjali kingdom.gd, hero.gd, building.gd, scenario.gd).

| # | Težina | Oblast | Bug | Gde | Predlog |
|---|---|---|---|---|---|
| 1 | kritično | Save/Load, Thornwood | `unit_id` čudovišta se ne čuva: posle nastavka „Slay the Elder Spirit“ ne može da se ispuni | save_game.gd:84-99, 270-315; scenario.gd `_spawn`, `on_killed` | Čuvati `unit_id`, `hunt`, `elite_name`, `summoner` |
| 2 | visoko | Random XL | XL uvek dobija 3 zmaja; „Slay the bosses“ 3/3 posle prvog | map_facts.gd:196-210; zone_gen.gd:2359; scenario.gd:643-648 | Brojati po instanci; ne pretvarati g4/s4 u zmaja |
| 3 | visoko | Thornwood finale | Elder Spirit može zauvek da čeka na ivici (join_wave, nema talasa, stealth) | scenario.gd:417-456; kingdom.gd:124 | `now: true` za cilj-bossa / join_wave odmah kad nema talasa |
| 4 | srednje | Talasi/UX | Talas sa 0 čudovišta: najava + „RAID! 0 monsters“ | kingdom.gd:177-199, 398-406 | Bez najave kad je total 0 |
| 5 | srednje | Karavan | Bounty na palom karavanu propada | kingdom.gd on_killed; entity.gd | Vratiti u riznicu |
| 6 | srednje | Save/Load TB | `kingdom_gold` karavana se ne čuva | caravan.gd:115-130 | save/restore |
| 7 | srednje | Pauza | Space pušta igru dok je Esc meni otvoren | hud.gd:72-76; main.gd:508 | Ignorisati Space uz meni |
| 8 | srednje | Slotovi | Nova kampanja preko slota ne briše stari suspend | campaign_menu.gd:111 | Obrisati suspend u `_create` |
| 9 | srednje | Slotovi | Igra drugog čvora/nove random mape tiho briše suspendovani meč | autosave.gd; session.gd suspend_path | Upozorenje ili slot po čvoru |
| 10 | srednje | Alat | check_maps: ključevi talasa za jedan seed, selektori događaja/ciljeva se ne proveravaju | tools/check_maps.gd | Više seed-ova + svi selektori |
| 11 | srednje | Pravila | Bounty na bossa privlači najviše 2 borca | config.gd:300; hero.gd `_find_bounty` | Limit jazbina za bossove |
| 12 | nisko-srednje | Save/Load | `lair_hp_mult` se ne primenjuje pri nastavku | main.gd:284-289 | Čuvati max_hp jazbine |
| 13 | nisko-srednje | Hero AI | Cleave pogađa netargetabilne jazbine i budi uspavane | hero.gd:1528-1537 | Preskočiti `not is_targetable()` |
| 14 | nisko-srednje | Dev data | Direktan prozorski start piše u suspend slot profila | autosave.gd:36-37; main.gd `_notification` | Bez Session.mode ne pisati |
| 15 | nisko | Scenario | `_destroyed_count` ne prepoznaje id/marker (latentno) | scenario.gd:230-242, 612, 628 | LairSelector |
| 16 | nisko | Scenario | `when` sa više ključeva gleda samo prvi (latentno) | scenario.gd:179-227 | AND |
| 17 | nisko | GH | Prvi after_wake red opatije ide dva puta | maps/gallows_hill.gd „rise“; kingdom.gd `_send_wave` | Ukloniti raid_now |
| 18 | nisko | Talasi | `next_wave_now` ne poštuje pause_raids (latentno) | kingdom.gd:204-210 | Odložiti u pauzi |
| 19 | nisko | UI | „Unlocked on later maps.“ se nikad ne prikazuje | selection_panel.gd:420 | begins_with("Locked") |
| 20 | nisko | Tekstovi | Wolf Queen „Its lair can be destroyed now“; elite_name se ne prikazuje | kingdom.gd on_killed; scenario.gd:435 | Ispraviti |
| 21 | nisko | HUD | Sat talasa u pauzi karavana broji do preskočenog termina | kingdom.gd seconds_to_raid | Preskočiti termin |
| 22 | nisko | Burst | Burst u toku se ne čuva; resume na oslobođenom Kingdom-u | kingdom.gd `_pour_out` | Čuvati / prekinuti na tree_exiting |
| 23 | nisko | Difficulty | `scale_waves` puca na „say“; after_wake se ne skalira | zone_gen.gd:1832-1838 | Popraviti |
| 24 | nisko | Kula | Kula Lv2/Lv3 može da dohvati vrata jazbine (sumnja) | config.gd:38-40, 982-985 | Meriti od den.door() |
| 25 | nisko | HUD | Siročići se računaju kao kapacitet | kingdom.gd:561-570 | Ne računati orphan |
| 26 | nisko | Latentno | Jazbina ubijena bez heroja (null hero) | kingdom.gd on_killed | Null provera, vratiti bounty |
| 27 | nisko | Alat | check_spacing: samo 24 pravca × 2 rastojanja | tools/check_spacing.gd:47-62 | Gušće |

## Nelogičnosti u pravilima
- Bossovi na random mapama na svakoj težini (komentar kaže Hard+); grana „Extra Hard XL zmaj“ mrtva.
- Bounty na bossa: najviše 2 borca, a bossovi su balansirani za 4-7 (#11).
- Družina kod bossa koji napada grad i dalje čeka okupljanje (325-710 px, ≥8 s).
- HH događaj „dire_wolf“ (960 s) uvek stvori Dire Wolf-a (trebalo je samo kao rezerva).
- KR „swamp_boils“ proverava jazbinu, ne samu Bog Mother.
- Monastery: otkaz prvog regruta ostavlja red izabranim.
- Prazni talasi: `dens_left()` broji uspavane i boss jazbine; `_sides_text` navodi i njih.
- Jazbina srušena tokom odloženog polaska: grupa se ne pojavi, a poruka je broji.
- Rally (Wolfvale): čuvari kapije napuštaju kamp.

## Propusti
- Save/Load ne čuva: unit_id, hunt, elite_name/veličina, summoner, _last_phase_at, kingdom_gold karavana, burst u toku, buff-ove i cooldown-e usluga, revive_ready_at, _vanished_until, max_hp jazbina.
- Suspend slotovi gaženi bez upozorenja (#8, #9, #14).
- Scenario selektori neprovereni; `wave_from("all")` uključuje uspavane.
- Bounty: pali karavan, jazbina bez heroja, nedostižna explore zastava bez otkaza.
- Mrtav meta `free_hero`.
- Alati mogu da kažu OK bez prave provere; build_guide.py duplira formule iz Config-a bez provere slaganja.

## Status (2026-12-01)
Popravljeno i provereno (parse, check_maps, check_spacing, probe u `scripts/dev/probes.gd`
`--probe-elder=<save|check|xl|audit|audit_check|burst|burst_check>`, `tools/check_slots.tscn`):
- #1 identitet čudovišta u save-u (unit_id, hunt, elite ime/veličina, summoner, faza bossa);
  Thornwood: Save & Quit sa živim Elder Spirit-om → resume → ubistvo → pobeda.
- #2 jedan boss od svake vrste; „Slay the bosses“ broji po primerku; bossovi na svim težinama.
- #3, #4 (prazni talasi bez najave), #5 (bounty palog karavana se vraća u riznicu), #6, #7, #8,
  #9 (poseban slot po random igri i po čvoru kampanje), #11, #12, #13, #14, #15, #16, #17, #18,
  #19, #20, #21, #22 (burst u toku je red sa vremenima i čuva se u save-u), #23 (`scale_waves`:
  „say“ i after_wake), #24 (razmak od jazbine meri se i od njenih vrata; vrata su 38-47 px od
  centra), #25 (siročići nisu kapacitet), #26.
- #10 check_maps proverava sve selektore na 5 seed-ova po mapi; #27 check_spacing: 48 pravaca,
  4 rastojanja, svaki par jednom (~4 min umesto ~7).
- Save heroja: buff-ovi, cooldown-i usluga, revive, vanish.
- HH dire_wolf samo kao rezerva; KR swamp_boils proverava Bog Mother; otkaz prvog regruta u
  Monastery-ju oslobađa red; sat talasa broji samo jazbine koje šalju.

Drugi krug (2026-12-01), popravljeno i provereno (`--probe-elder=fixes`):
- Razmak: osnova zgrade se meri i po nogama zidova na bočnim uglovima (iso tlo se penje ka
  uglovima, `Building.BASE_SLOPE`); tavern + guild_berserker više se ne preklapaju, najveće bočno
  preklapanje 0 px, check_spacing OK (tolerancija nije dirana).
- „RAID! N“ i strane talasa: grupa vremenskog talasa čija jazbina padne pre polaska skida se sa
  broja i strana (GV 5→3, HH 6→2); skriptovani talasi ne menjaju sat ni broj.
- `wave_from("all")` šalje samo budne jazbine (HH: Dire Den spava i ne ide).
- Družina se ne okuplja protiv protivnika koji napada grad (raider, ili do 450 px od zgrade,
  `COOP.town_threat_radius`).
- Rally (Wolfvale): čuvari kapije ostaju u kampu (8 i 56 čuvara, nijedan nije otišao).
- Mrtav meta `free_hero` obrisan (nagradni heroj živi u zamku, ne zauzima mesto u gildi).
- Explore zastava na mesto do kog heroji ne mogu da dođu se odbija (`Game.is_reachable`), zlato
  se ne uzima; izbor: odbijanje umesto kasnijeg otkaza, jer se tlo tokom mape samo otvara.
- Formule vodiča: `tools/guide/check_numbers.py` poredi hero_curve, boss_block i statove
  čudovišta po nivou sa igrom (1742 vrednosti, OK).
- Marketplace ostaje 200 g (povraćaj od postavljanja 130 s, ne dominira; PLAN.md).

- Bot (dev): zgradu koju nivo zamka još ne dozvoljava preskače (ranije je blokirala sve sledeće);
  Blacksmith od 4 heroja; za sledeći nivo zamka štedi pre bounty-ja čim ga igra dozvoljava (Lv2:
  2 zgrade, Lv3 po pravilu mape), pa Marketplace / Monastery čim se otključaju.
