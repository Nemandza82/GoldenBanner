# Kingdom Game (working title)

Original isometric fantasy kingdom sim with indirect hero control (bounties). Godot 4, GDScript.
Design and art direction: [docs/DESIGN.md](docs/DESIGN.md).
Concept art history, user feedback and OPEN QUESTIONS: [docs/CONCEPT-LOG.md](docs/CONCEPT-LOG.md);
read it first, it says where we left off.

## Working with the user
- Always reply in Serbian (latin). The user is a developer who also runs other projects
  (e.g. DressDesk); this game is a separate side project built mostly by AI agents.
- The user approves art direction. Show generated images and ask before locking in a style.
- Status (2026-11-27): Godot is NOT installed yet, so the prototype code is untested.
  Current art favourite: the user's own dark medieval pixel-art concept sheet
  (`concept/golden-banner-sheet.png`, adapted from their other game); not locked in yet.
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
- Graphics are placeholder `_draw()` code until the sprite pipeline exists. Keep game logic
  separate from drawing so sprites can replace `_draw()` later.
- Prefer creating nodes in code or text `.tscn` files; never rely on editor-only steps.
- Static typing everywhere. Values that may hold freed instances go through `is_instance_valid`.

## Structure
- `scripts/game.gd`: autoload `Game` (treasury, messages)
- `scripts/entity.gd` → `unit.gd` → `hero.gd`, `monster.gd`; `building.gd` (castle/guild/lair)
- `scripts/main.gd`: world setup, UI, camera, player input

## Run / check
- Run: `godot --path .`
- Parse check: `godot --headless --path . --quit` (look for SCRIPT ERROR in the output)
