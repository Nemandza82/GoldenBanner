# Kingdom Game (working title)

Original isometric fantasy kingdom sim with indirect hero control (bounties). Godot 4, GDScript.
Design and art direction: [docs/DESIGN.md](docs/DESIGN.md).
Concept art history, user feedback and OPEN QUESTIONS: [docs/CONCEPT-LOG.md](docs/CONCEPT-LOG.md);
read it first, it says where we left off.

## Working with the user
- Always reply in Serbian (latin). The user is a developer who also runs other projects
  (e.g. DressDesk); this game is a separate side project built mostly by AI agents.
- The user approves art direction. Show generated images and ask before locking in a style.
- Status (2026-11-27): playable campaign of 4 random-layout maps (Green Valley, Howling Hills,
  Spider Woods, Troll Bridge) + skirmish; Warrior + Rogue heroes, wolves. Mechanics, AI, UI/UX and
  the map generator are ported from the user's Roblox version (`c:/Users/Nemanja/work/RobloxGames/majesty_blox`,
  read only); graphics are this project's. Current plan, decisions and agent state:
  [docs/PLAN.md](docs/PLAN.md). Godot 4.7 is
  installed via winget: `%LOCALAPPDATA%/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/godot_console.exe`.
  Demo hero classes: Warrior (brave tank) and Rogue (greedy, flees when 2+ monsters are near);
  the Ranger was replaced by the Rogue for the demo (user decision).
- The user's ChatGPT-made concept sheets in `concept/Fearbane *.png` are the art reference for
  all units/buildings (dark medieval pixel art). Image generation uses Nano Banana until the
  user provides an OpenAI key.
- AI image edits degrade detail and garble small text. To change text on finished art, edit the
  ORIGINAL image with a script (`tools/concept/rebrand_sheet.py`: inpaint old text, draw new text
  with matched font/size/color) instead of re-running the model.
- Images are PNG only (lossless). The Gemini API always returns JPEG and has no PNG option, so
  the generator scripts convert on arrival (`tools/art/save_png.mjs`).
- Character names stay Anglo-Saxon as in the user's original sheet (Fearbane, John, William,
  Eleanor); do not swap in Slavic names.

## Asset pipeline (planned)
- 2D images (concepts, tiles, icons, portraits): Nano Banana 2 via `tools/concept/generate.mjs`,
  key in env `GEMINI_API_KEY` (never print or commit it; `.env` is gitignored).
- Units and buildings: AI image-to-3D (Meshy first, Tripo for comparison) → auto-rig / Mixamo →
  Blender Python script renders 8 directions at a fixed isometric camera → sprite sheets.

## Rules
- Balance is done for the CAMPAIGN; random maps only DERIVE from the campaign numbers by one
  documented rule (e.g. unique bosses: Config.boss_block scales the campaign stats by the expected
  party's strength on that size), never tuned separately. Balance runs (bot) never change the game:
  they give proposals (from -> to, why) that the user approves.
- Win rate is not enough: every bot report gives the FALLEN HEROES per game (min/avg/max) next to the
  wins, and flags "prelako" (too easy) when games are won with ~0 deaths (a win with a few fallen
  heroes is the target feel on easy maps).
- This is an ORIGINAL game: never use names, characters, art, music or text from existing games.
- Code, comments AND all player-facing text in the game are in English (user decision 2026-11-27).
  Replies to the user and the docs in `docs/` stay in Serbian (latin).
- Keep game logic separate from presentation (logic in Unit/Hero/Building, visuals in
  UnitView/EntityOverlay/sprites) so art can be swapped without touching gameplay.
- Prefer creating nodes in code or text `.tscn` files; never rely on editor-only steps.
- Static typing everywhere. Values that may hold freed instances go through `is_instance_valid`.
- FIX THE WHOLE CLASS, NOT THE INSTANCE (user principle 2026-11-30): when a bug or slip is found,
  first find every other place where the same kind of mistake can happen (other maps, units,
  buildings, screens, texts) and fix them all. Where it can recur, remove the cause (one source of
  truth instead of copies) and add an automatic check so it cannot come back. Report what else was
  found, not only the case the user saw.

## Structure
- Autoload `Game` (`game.gd`): treasury, messages, selection, nav grid (AStarGrid2D, 16 px cells).
- Rules/data: `config.gd` (all tunables), `kingdom.gd` (economy, building rules, unlocks, progress in
  `user://progress.cfg`), `fog_of_war.gd` + `fog_view.gd`.
- Entities: `entity.gd` -> `unit.gd` -> `hero_stats.gd` (`HeroStats`: data, stats, gear, combat, XP) -> `hero.gd`
  (AI: priorities, bounties, danger check `Config.DANGER`, coop, rest, shopping); `hero_card.gd` (`HeroCard`, card text); `monster.gd`;
  `building.gd` (castle, guilds, tavern, blacksmith, dens; construction, upgrades); `explore_flag.gd`.
- Maps: `map_layout.gd` (`MapLayout`, pure data contract); every layout comes from the zone
  generator (`scripts/mapgen/zone_gen.gd`, templates in `scripts/mapgen/templates/`, campaign
  layouts in `scripts/mapgen/campaign/`); `map_gen.gd` (`MapGen`: CAMPAIGN, map_info,
  generate_map and the layout kit ZoneGen uses); `scripts/maps/*.gd` hold only `info()` (unlocks,
  objectives, events, the wave table "waves", grace period). Waves: `wave_table.gd` (`WaveTable`,
  docs/WAVE-TABLES.md); lair names in map data: `lair_selector.gd` (`LairSelector`).
- World presentation: `world_map.gd` (`WorldMap.build(root, layout)` -> `Terrain`), `terrain.gd` +
  `terrain.gdshader` (tiles + props + nav from the layout, `wear_ground()`), `cast_shadow.gd`
  (`CastShadow.attach`, shadows fall up-left), `building_lights.gd` (`BuildingLights.attach`),
  `lighting.gd` (`Lighting.set_daylight(t)`).
- `main.gd` (`Main`): setup from layout, fixed 1x camera, input, placement. Dev only, split out
  (docs/CODE-AUDIT.md D1): `scripts/dev/cli_args.gd` (`DevCli`, the `--` options of direct starts),
  `dev/autoplay_bot.gd` (`DevBot`, `--autoplay` + result lines), `dev/probes.gd` (`DevProbes`,
  `--probe-*`, `--shot`, `--wave-timeline`), `dev/power_sim.gd` (`DevPowerSim`, power/roster tables);
  they hold `m: Main`. `hud.gd` (top bar,
  build bar bottom-left), `selection_panel.gd` (details + actions bottom-right), `unit_view.gd`
  (8-direction sprites), `entity_overlay.gd`, `ground_ring.gd`, `build_ring.gd`.

## Art pipeline (current)
- Unit sheets: `tools/art/nb.mjs` with a direction template (`tools/art/make_template.py`) +
  concept crops as refs -> `tools/art/slice_sheet.py --index` to number sprites ->
  picks in `tools/art/export_units.sh` -> `assets/units/<unit>/<anim>_<dir>_<i>.png`.
- Buildings: `tools/art/export_buildings.py`; UI icons: `tools/art/export_ui.sh`.
- ART STANDARD (read before making any art): [docs/ART-STANDARD.md](docs/ART-STANDARD.md). 1 art px =
  1 world px at zoom 1, scale table, colors, light from the front-right so shadows fall up-left (old AI
  art is still lit top-left, to be regenerated), every standing object casts a `CastShadow`,
  buildings get `BuildingLights`. Check with `python tools/art/check_assets.py`.
- Terrain is built at runtime from a `MapLayout` by `scripts/terrain.gd` (+ `terrain.gdshader`);
  tiles: `tools/art/export_tiles.py` -> `assets/terrain/tiles/`; props: `tools/art/export_props.py`
  -> `assets/terrain/props/` (+ `props.json`); preview without the game:
  `godot --path . -s res://scripts/terrain_preview.gd -- --map=<id> --seed=N "--shots=x,y,zoom,file.png"`.
## Game guide (keep in sync)
- The user's guide (maps table, heroes, enemies, buildings with art per level, lairs) is GENERATED:
  `python tools/guide/build_guide.py` -> `docs/guide/index.html` + `docs/guide/img/` + `docs/guide/files.json`.
  It parses `config.gd`, map `info()` and campaign `template()` directly (no Godot). Published at
  https://claude.ai/artifact/WmZV8paUgnX2Kg22xvbYGe: republish with `url` + `file_path` docs/guide/index.html
  + `files` = the map in files.json.
- Rebuild and republish after ANY change to heroes, enemies/bosses, buildings, abilities, gear, waves,
  maps (info/events/objectives/layout) or building/unit art.
- Text is generated too: objectives and events come from Serbian templates per trigger/action kind
  (`MapCtx` in the builder). A kind without a template prints `WARNING ... has no template` and falls
  back to the English data text: add a template. What data can't say goes in `tools/guide/notes_sr.json`
  (keys `map.<id>`, `hero.<cls>`, `building.<kind>`, `marker.<name>`; ability templates `enemy.<key>`, `enemy.ai.<taste>`, `effect.<key>`, `guild.<key>`, `ability.<feature id>` with `{v}`/`{C:NAME}` placeholders: numbers always come from the data; every enemy/hero/feature/ability key without a template is a build WARNING); each note stores a
  hash of its data, and the build warns `note may be stale: <key>` when the data changed but the note
  did not: fix the note (or `--ack <key>` if it is still right). Page style: `tools/guide/guide.css`.
- Proposals for review (NOT in the game) live in a separate artifact "Golden Banner predlozi":
  https://claude.ai/artifact/62piYtkseM8MFdQg4SQDjT, built by `python tools/guide/build_proposals.py`
  -> `docs/proposals/` (publish with `url` + `files` from docs/proposals/files.json). Proposal text:
  `tools/guide/proposals_sr.json`; open decisions and decisions taken: `tools/guide/decisions_sr.json`
  (the coordinator updates it after every user decision, then rebuilds and republishes). New proposals
  go there; approved ones move into the game, and so into the guide (remove them from proposals).
- Wave tables: drafts are `tools/guide/wave_drafts/<map>.json` (the map info "waves" dict, optionally
  `{"waves": ..., "note": "..."}`) and show in the PROPOSALS artifact ("NACRT"). Once a map's table is in
  its info() "waves", it shows in the GUIDE (map section) and leaves the proposals automatically; a
  draft that differs from the live table shows in the proposals as "IZMENA PREDLOGA". Rebuild and
  republish both artifacts when a draft or a map's waves change.
- Unique bosses and their abilities are in the game (Config ENEMIES, `boss_abilities.gd`); the guide renders the
  abilities from data (`boss_ability_text`; an unknown ability key is a build WARNING).

## Run / check
- Run: `godot --path .` (camera zoom is fixed at 1x by design; no wheel zoom)
- TEST SUITE (RULE: run it before every commit; it must print `TESTS OK`):
  `python -X utf8 tools/tests/run_tests.py` (fast set ~4 min: parse of every script, waits lint, maps,
  slots, playlog, guide numbers, named probes); `--full` adds spacing (~4 min), slow probes and bot smoke
  games; `--list`; `run_tests.py gear cancel` runs only those. One Godot at a time, each test with
  a timeout; a script error stops a test at once. Probes are named: `--probe=<name>[:arg]`
  (`scripts/dev/probes.gd` NAMED + `DevCli.PROBE_FLAGS`); a new check = a probe printing
  `PROBE ... -> PASS/FAIL` + one `T(...)` line in run_tests.py. Every wait on game time must also
  end on `Game.over` (time stops when a match ends; lint `tools/tests/lint_waits.py`), and tests that
  are not about combat make the town unbreakable.
- Parse check alone: `godot --headless --path . res://tools/tests/parse_all.tscn`. After adding a new
  `class_name` file run `godot --headless --path . --import` once to refresh the class cache.
- Spacing check (RULE: run it after every new or changed building/lair art, meta, art_levels.json,
  level count or BUILD_GAP): `godot --headless --path . res://tools/check_spacing.tscn` (~4 min)
  must print `SPACING CHECK OK`. Spacing has ONE rule and ONE knob: `Kingdom.spacing_conflict`
  keeps the drawn BASES (`Building.base_of`: walls + ground props at ground level, union of every
  look a kind can reach, measured from the PNGs; the ground band climbs toward the side corners,
  `BASE_SLOPE`, so outer wall feet count) `Config.BUILD_GAP` apart. Side by side sprites
  must never overlap (the check fails); in depth the front roof may cover the back base (allowed).
  Placement, the ghost and the bot all go through `Kingdom.placement_error`; never add a second
  spacing test. `-- --show=a,b` / `-- --town=k1,k2,...` print allowed spots / a tight test town.
- Map check (RULE: run it after every change to a map, an enemy, a lair, a boss or an unlock):
  `godot --headless --path . res://tools/check_maps.tscn` must print `MAP CHECK OK` (exit 1 and
  `MAP CHECK FAIL` otherwise). It checks every player-facing map text (description, objective,
  story, events, NEW HERE, tips) against what the map really holds, the "clear every lair" wording
  against the objectives, and that info() has no stale "size". What a map holds (enemies, lairs,
  bosses, size in tiles, castle cap, unlocks, what is NEW) comes ONLY from `MapFacts`
  (`scripts/map_facts.gd`); never write a second list. Info "new" items are flavor only and name
  what they announce in "about": [ids]; new things without an item get a generated line.
  It also resolves every selector of events, objectives and "lair_states" (lairs, markers, kill
  targets, objective ids, caravan routes) on several seeds.
- Suspend slot check (after changes to Session / SaveGame / RandomSaves / the menus' Continue):
  `godot --headless --path . res://tools/check_slots.tscn -- --ui-profile-dir=<empty folder>`
  (random A Save & Quit, random B 3+ min then app close, both listed, A resumes into its own
  file; campaign: one suspend file per world map node); must print `SLOTS CHECK OK`.
- Guide numbers check (RULE: before rebuilding the guide, and after changing Config.hero_curve /
  boss_block, Monster.setup, ENEMIES or HEROES): `python -X utf8 tools/guide/check_numbers.py`
  must print `GUIDE NUMBERS OK`. It runs `res://tools/guide/dump_numbers.tscn` headless and
  compares the game's hero_curve, boss_block and monster stats per level with the Python copies
  in `tools/guide/build_guide.py`; any difference FAILS (fix the guide's copy, never the check).
- Options after `--`: `--map=<green_valley|howling_hills|spider_woods|troll_bridge>`, `--seed=N`,
  `--skirmish` (a random zone map; `--size=S|M|L|XL`, `--template=<id>`), `--autoplay`, `--speed=N`,
  `--time-limit=<s>`, `--wave-timeline` (waves per lair, town can't fall), `--result-file=<path>`, `--layout-png=<file>` (save the
  layout and quit), `--shot=<file.png> --shot-time=N [--cam=x,y,zoom] [--select=<kind>]`.
- Headless balance run: `godot --headless --path . --quit-after 16000 -- --autoplay --speed=6 --map=<id> --seed=N`
  (keep at most 3 Godot processes in parallel, each with a timeout). Campaign layouts are curated
  (fixed per map): `--seed`/`--play-seed=N` only seed the gameplay RNG; a game is reproducible only
  with a fixed frame step (`godot --fixed-fps 60 ... --speed=1`, bot_batch's default). Bot styles `--bot-style=
  default|thrifty|aggressive|human`. Batches + summary (wins, fallen min/avg/max, "PRELAKO", tempo of
  what the map introduces): `python -X utf8 tools/tests/bot_batch.py --maps a,b --styles default,human --games N`.
- Play log: the player's own games (from the menus, not bot/probe/headless) append one record each
  (`GameRecord`, `scripts/game_record.gd`) to `user://playlog/<yyyy-mm>.jsonl` (never progress/saves);
  `python -X utf8 tools/tests/playlog_report.py [--list] [--bot <batch results.jsonl>]`.
- Windows build: `powershell -ExecutionPolicy Bypass -File tools\build_installer.ps1` -> `build/windows/GoldenBanner.exe`
  + `build/installer/GoldenBanner-Setup-<ver>.exe` (preset `export_presets.cfg`, Inno script `installer/golden_banner.iss`;
  scripts export as text so `DirAccess` listing of `.gd` templates keeps working; non-resource `*.json` via include_filter).
