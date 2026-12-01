# Audit koda (2026-11-30, samo čitanje)

Linije važe za stanje u trenutku audita; `kingdom.gd`, mape i config su se menjali paralelno.

## Sumarna tabela (po vrednosti)

| # | Oblast | Problem | Fajl:linije | Uticaj | Trud | Predlog |
|---|---|---|---|---|---|---|
| 1 | Bug | `raids_paused_until` se ne snima: posle Save & Quit tokom pauze karavana talasi kreću odmah | kingdom.gd:116, scenario.gd:368-372, save_game.gd:134-141/353-372 | visok | S | Dodati u save/restore (relativno na now) |
| 2 | Bug/UX | „Classic“ random mapa daje kampanjsku mapu sa njenim ciljevima i događajima; GV/HH sa fiksnim seed-om | map_gen.gd:93-95, main.gd:256-257, ui/random_map_setup.gd:212, scenario.gd:41-49 | visok | S-M | Ukloniti „Classic“ ili skirmish bez objectives/events |
| 3 | main.gd | ~1500 od 2481 linija su probe, bot, balance log | main.gd:18-117, 821-2412 | visok | M | Iseliti u scripts/dev/ (cli_args, probes, autoplay_bot, power_sim) |
| 4 | Mrtvo | Klasični generator: 8× `generate(kit)` + ~15 kit metoda u MapGen | maps/*.gd, map_gen.gd:96-103, 162-470 | visok | M | Obrisati posle potvrde |
| 5 | Duplikat | Skeniranje fog granice dva (tri) puta | kingdom.gd:767-823 `scout_spot`, main.gd:1519-1578 `_frontier_pass`, 1596-1617 | srednji | M | `FogOfWar.frontier_cells` + `Game.reachable` |
| 6 | SSOT | Lair selektor dva puta, različita pravila ("*" vs "all", marker 160 px) | wave_table.gd:44-48, scenario.gd:110-132, kingdom.gd:216 | srednji | S | Jedan `LairSelector.matches()` |
| 7 | Stari raid sistem | `raids` ključ, raid_pack, den_growth, raids scaling, `_fallback_group` | main.gd:303-308, zone_gen.gd:206-211/345-358, difficulty.gd:62-67, wave_table.gd:138-173 | srednji | M | Ukloniti kad sve mape imaju "waves" |
| 8 | SSOT | Dva sistema napretka kampanje u istom progress.cfg | game.gd:8,19-22,112-135; campaign.gd; main.gd:228-233,600,779-781 | srednji | M | Ukloniti linearni progres iz Game |
| 9 | Duplikat | Najsporija brzina grupe 3× | kingdom.gd:288-292, 421-423, 841-843 | srednji | S | `WaveTable.group_speed()` |
| 10 | Duplikat | `_set_marching` = `_burst_raider` | kingdom.gd:354-361 / 864-869 | nizak | S | Jedna `_make_raider()` |
| 11 | SSOT | Tema HUD-a kopija UiTheme | hud.gd:15-18, 86-128 | srednji | S | Koristiti UiTheme |
| 12 | Privatni pristup | save/hud/caravan/scenario čitaju privatna polja Kingdom-a | save_game.gd, hud.gd:518-522, caravan.gd:45, scenario.gd:407 | srednji | M | `Kingdom.save_state()/load_state()`, javni getteri |
| 13 | Mrtvo | `_build_terrain` fallback, nepotreban `Terrain.new()` | main.gd:530, 576-594 | srednji | S | `WorldMap.build()` direktno |
| 14 | SSOT | `NAV_CELL := 16` dva puta | game.gd:7, terrain.gd:46 | srednji | S | Jedna konstanta |
| 15 | Duplikat | Bot `_near_road` vs `Terrain._road_dist` | main.gd:1585-1591, terrain.gd:1099 | nizak | S | Javni `Terrain.road_distance()` |
| 16 | Duplikat | „Zastava u blizini“ 3 petlje | main.gd:1484, 1541, 1608 | nizak | S | `_flag_near()` |
| 17 | Mrtvo | Stari share sa iscelitelјima | kingdom.gd:1316-1330, hero.gd:87/702, config.gd:1068/1093 | nizak | S | Obrisati |
| 21 | Duplikat | `_crowd()` = `_monsters_near()` | hero.gd:1122 / 1304 | nizak | S | Spojiti |
| 22 | Duplikat/bug | `_bounty_score` bez bias-a za karavane koji `_find_bounty` ima | hero.gd:1145-1148 / 1183-1192 | srednji | S | Ista formula |
| 23 | Duplikat | banner logika ponovljena | kingdom.gd:171-175 / 879-884 | nizak | S | Zvati `_banner()` |
| 24 | Složenost | `main._ready` ~360 linija | main.gd:120-479 | srednji | M | MatchSetup.resolve/build_info, _populate_world, _build_ui |
| 25 | Magični brojevi | Skirmish/zone pravila u main.gd | main.gd:300-302, 326-328 | srednji | S | Config / ZoneGen.random_info |
| 26 | Duplikat | Ime veličine petljom umesto `ZoneGen.size_name` | main.gd:280-286 | nizak | S | |
| 27 | Dupli tok | Intro kartica + „Begin“ samo za testove; `kingdom.start()` 2× u UI testovima | hud.gd:68,379-395; main.gd:477-478; game_menus.gd:184-192 | nizak | M | Ukloniti |
| 28 | Perf | `Unit._separation()` O(n²) po frejmu | unit.gd:255-268 | srednji (L/XL) | M | Spatial hash |
| 29 | Perf | `ring.set_areas()` svaki frejm, ring se ne crta | main.gd:726, build_ring.gd:16 | nizak | S | Samo kad SHOW |
| 30-31 | Mrtvo | Stari BuildRing API; `WorldMap.demo_layout` | build_ring.gd, world_map.gd:6-54 | nizak | S | Obrisati |
| 32 | Magični brojevi | Pragovi ličnosti, default retreat 0.3 | hero.gd:36, 1734 | nizak | S | Config |
| - | Perf | `raid_active()` skenira sva čudovišta, zove se po heroju po frejmu | hero.gd:298,355,612; hud.gd:518 | srednji | S | Keš po frejmu |
| - | SSOT | Početno zlato fallback 600 (main/zone_gen) vs Config 300 | main.gd:328, zone_gen.gd:203, config.gd:8 | nizak | S | Jedna vrednost |
| - | Čitljivost | Tabovi umesto `\` nastavka; doslovni novi red u stringu | main.gd:1316/1353/1392, 902-903 | nizak | S | Očistiti |

## Sigurno mrtvo (0 referenci)
`Kingdom._pack_names`, `_raid_den`, `_share_with_healers` (+ `Hero.healed_at`, priestess `"share"`), `Kingdom.build_radius()`,
`Building.sprite_rect`, `Building.spawns_text`, `ZoneState.state_of`, `Game.block_circle`, `TerrainStreamer.loaded_count`,
`ZoneGen._in_gate`, grana posle `return` u `main._build_terrain`, `has_method("build_async")` provera,
Config `HERO_RETREAT_FRACTION` (koristiti ili obrisati), `ROGUE_DRINK_CHANCE`, `FLAG_SIGHT`, `Game.next_seed`,
`raid_pack`/`raids.pack`, `den_growth_*`, `spawn_interval`/`max_alive` u lair spec-ovima, BuildRing `center/radius/_list`,
dupli doc red unit.gd:209. `main._clamp_camera` je wrapper sa jednim pozivom.

## Verovatno mrtvo (potvrda)
Klasični generator (8× `generate(kit)` + kit funkcije); `WaveTable._fallback_group` + `"raids"`; opcija „Classic“ i
`generator: "classic"` default; linearni progres u Game i „Next Map“ tok; intro kartica; `WorldMap.demo_layout`;
stare probe (`--probe-waves` više ne radi ispravno, `--probe-worktime/names/roster/roster2/door/orphans`);
tools/concept/replace_outrider.py, tools/art/preview_frames.py, tools/perf/*, tools/art/stuck_probe.gd.

## Usput uočeni bugovi
1. Pauza talasa (karavan) se gubi pri Save & Quit.
2. „Classic“ random = kampanjska mapa sa zadacima; GV/HH uvek isti seed.
3. `--probe-waves` menja `raids`, a tabela čita `waves`: proba ne radi.
4. `_bounty_score` bez karavanskog bias-a: vitez poredi loot i čuvanje drugom formulom.
5. `--ui-begin`/`--ui-esc`: `kingdom.start()` dvaput (samo UI testovi).
6. Fallback početnog zlata 600 vs 300.
7. Direktan start kampanje bez Session-a upisuje legacy progress.cfg (može da zagadi napredak).

## Preporučen redosled
1. Bug 1. 2. Odluka o „Classic“. 3. Brisanje sigurno mrtvog. 4. Razbijanje main.gd na scripts/dev/.
5. Uklanjanje raids/fallback ostataka. 6. Spajanje fog granice, lair selektora, `Kingdom.save_state`. 7. Performanse pre L/XL testa.
