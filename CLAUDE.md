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
- This is an ORIGINAL game: never use names, characters, art, music or text from existing games.
- Code, comments AND all player-facing text in the game are in English (user decision 2026-11-27).
  Replies to the user and the docs in `docs/` stay in Serbian (latin).
- Keep game logic separate from presentation (logic in Unit/Hero/Building, visuals in
  UnitView/EntityOverlay/sprites) so art can be swapped without touching gameplay.
- Prefer creating nodes in code or text `.tscn` files; never rely on editor-only steps.
- Static typing everywhere. Values that may hold freed instances go through `is_instance_valid`.

## Structure
- Autoload `Game` (`game.gd`): treasury, messages, selection, nav grid (AStarGrid2D, 16 px cells).
- Rules/data: `config.gd` (all tunables), `kingdom.gd` (economy, building rules, unlocks, progress in
  `user://progress.cfg`), `fog_of_war.gd` + `fog_view.gd`.
- Entities: `entity.gd` -> `unit.gd` -> `hero.gd` (AI priorities, personalities), `monster.gd`;
  `building.gd` (castle, guilds, tavern, blacksmith, dens; construction, upgrades); `explore_flag.gd`.
- Maps: `map_layout.gd` (`MapLayout`, pure data contract), `map_gen.gd` (`MapGen`, port of MapKit,
  seeded), `scripts/maps/*.gd` (one `generate(kit)` + per-map data: unlocks, starting_heroes,
  reveal_dens, den growth, grace period).
- World presentation: `world_map.gd` (`WorldMap.build(root, layout)` -> `Terrain`), `terrain.gd` +
  `terrain.gdshader` (tiles + props + nav from the layout, `wear_ground()`), `cast_shadow.gd`
  (`CastShadow.attach`, shadows fall up-left), `building_lights.gd` (`BuildingLights.attach`),
  `lighting.gd` (`Lighting.set_daylight(t)`).
- `main.gd`: setup from layout, fixed 1x camera, input, placement, autoplay bot; `hud.gd` (top bar,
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
## Run / check
- Run: `godot --path .` (camera zoom is fixed at 1x by design; no wheel zoom)
- Parse check: `godot --headless --path . --quit` (look for SCRIPT ERROR). After adding a new
  `class_name` file run `godot --headless --path . --import` once to refresh the class cache.
- Options after `--`: `--map=<green_valley|howling_hills|spider_woods|troll_bridge>`, `--seed=N`,
  `--skirmish`, `--autoplay`, `--speed=N`, `--result-file=<path>`, `--layout-png=<file>` (save the
  layout and quit), `--shot=<file.png> --shot-time=N [--cam=x,y,zoom] [--select=<kind>]`.
- Headless balance run: `godot --headless --path . --quit-after 16000 -- --autoplay --speed=6 --map=<id> --seed=N`
  (keep at most 3 Godot processes in parallel, each with a timeout).
