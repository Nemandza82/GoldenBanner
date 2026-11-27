# Kingdom Game (working title)

Original isometric fantasy kingdom sim with indirect hero control (bounties). Godot 4, GDScript.
Design and art direction: [docs/DESIGN.md](docs/DESIGN.md).
Concept art history, user feedback and OPEN QUESTIONS: [docs/CONCEPT-LOG.md](docs/CONCEPT-LOG.md);
read it first, it says where we left off.

## Working with the user
- Always reply in Serbian (latin). The user is a developer who also runs other projects
  (e.g. DressDesk); this game is a separate side project built mostly by AI agents.
- The user approves art direction. Show generated images and ask before locking in a style.
- Status (2026-11-27): playable demo (one map, Warrior + Rogue heroes, wolves). Godot 4.7 is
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
- `scripts/game.gd`: autoload `Game` (treasury, messages)
- `scripts/entity.gd` → `unit.gd` → `hero.gd`, `monster.gd`; `building.gd` (castle/guild/lair)
- `scripts/main.gd`: world setup, camera, player input, raids; `hud.gd` UI; `world_map.gd` map;
  `unit_view.gd` (8-direction sprites) and `entity_overlay.gd` (HP bar, bounty flag)

## Art pipeline (current)
- Unit sheets: `tools/art/nb.mjs` with a direction template (`tools/art/make_template.py`) +
  concept crops as refs -> `tools/art/slice_sheet.py --index` to number sprites ->
  picks in `tools/art/export_units.sh` -> `assets/units/<unit>/<anim>_<dir>_<i>.png`.
- Buildings: `tools/art/export_buildings.py`; UI icons: `tools/art/export_ui.sh`.
- ART STANDARD (read before making any art): [docs/ART-STANDARD.md](docs/ART-STANDARD.md). 1 art px =
  1 world px at zoom 1, scale table, colors, light from the upper left, every standing object casts
  a `CastShadow`. Check with `python tools/art/check_assets.py`.
- Terrain is built at runtime from a `MapLayout` by `scripts/terrain.gd` (+ `terrain.gdshader`);
  tiles: `tools/art/export_tiles.py` -> `assets/terrain/tiles/`; props: `tools/art/export_props.py`
  -> `assets/terrain/props/` (+ `props.json`); preview without the game:
  `godot --path . -s res://scripts/terrain_preview.gd -- --map=<id> --seed=N "--shots=x,y,zoom,file.png"`.
  The old painted map (`art/map/`) is reference only.

## Run / check
- Run: `godot --path .`
- Parse check: `godot --headless --path . --quit` (look for SCRIPT ERROR in the output)
- Headless balance run: `godot --headless --path . --quit-after 16000 -- --autoplay --speed=6`
- Screenshot: `godot --path . -- --shot=<file.png> --shot-time=3 [--cam=x,y,zoom] [--autoplay]`
