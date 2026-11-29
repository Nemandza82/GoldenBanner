#!/usr/bin/env bash
# Re-exports all unit frames from the AI sheets (art/v3) into assets/units/<unit>/.
# Frame picks reference blob indices printed by: slice_sheet.py <sheet> --index <contact.png>
# Missing directions are resolved in-game (mirror W<->E etc., or nearest available direction).
# Scales are chosen so every unit has the same on-screen size as its walk cycle.
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
rm -rf assets/units && mkdir -p assets/units
ALL8="S:0-3;SE:4-7;E:8-11;NE:12-15;N:16-19;NW:20-23;W:24-27;SW:28-31"
pick() { echo "$ALL8" | sed "s/\([A-Z]*\):/$1_\1:/g"; }

# Warrior
$S art/v3/warrior-walk.png   --out assets/units/warrior --scale 5.0  --cell 64,64 --pick "$(pick walk)"
$S art/v3/warrior-attack.png --out assets/units/warrior --scale 4.4  --cell 72,64 --pick "$(pick attack)"
$S art/v3/warrior-death.png  --out assets/units/warrior --scale 10.4 --cell 80,64 --pick "death_S:0-3;death_SE:4-7"

# Rogue (v4 redesign 2026-11-28: charcoal hood, gold trim, red scarf). Old v3 frames: art/v3/rogue-old-frames/
$S art/v4/rogue-walk.png     --out assets/units/rogue --scale 4.6 --cell 64,64 --pick "$(pick walk)"
# attack_S from its own one-row sheet (the S row of attack2 turns sideways); SW mirrors SE (attack2's SW row lunges right).
$S art/v4/rogue-attack2.png  --out assets/units/rogue --scale 4.6 --cell 72,64 --pick "attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16-19;attack_NW:20-23;attack_W:24-27"
$S art/v4/rogue-attack-s.png --grid 4,1 --out assets/units/rogue --scale 17.9 --cell 72,64 --pick "attack_S:0-3"
$S art/v4/rogue-death-clean.png --grid 4,2 --out assets/units/rogue --scale 10.8 --cell 80,64 --pick "death_S:0-3;death_SE:4-7"

# Ranger (v4)
# Cells are 72 high because the drawn bow reaches above the head. attack_S comes from a second sheet
# (the model cannot foreshorten a shot at the viewer: she faces us and shoots sideways).
$S art/v4/ranger-walk.png    --out assets/units/ranger --scale 4.9 --cell 64,72 --pick "$(pick walk)"
$S art/v4/ranger-attack.png  --out assets/units/ranger --scale 4.9 --cell 72,72 --pick "attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16-19;attack_NW:20-23"
$S art/v4/ranger-attack-s.png --out assets/units/ranger --scale 10.6 --cell 72,72 --pick "attack_S:0-3"
$S art/v4/ranger-death.png --grid 4,2 --out assets/units/ranger --scale 10.6 --cell 80,72 --pick "death_S:0-3;death_SE:4-7"

# Wolf
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 4.0  --cell 100,64 --pick "$(pick walk)"
$S art/v3/wolf-attack.png    --out assets/units/wolf --scale 4.2  --cell 100,64 --pick "attack_E:24,25,29,28;attack_N:16,17,19,17"
# S/NE and SE attacks (2026-11-29): one 3-row sheet (S, SE, NE; its SE row faced sideways) + one SE row.
# Row 3 frame 11 turns to NW, so NE ends on its first crouch again. NW/SW/W mirror in game.
$S art/v4/wolf-attack-s-ne.png --out assets/units/wolf --scale 9.0  --cell 100,64 --pick "attack_S:0-3;attack_NE:8,9,10,8"
$S art/v4/wolf-attack-se.png   --out assets/units/wolf --scale 20.0 --cell 100,64 --despeckle 30 --pick "attack_SE:0-3"
$S art/v3/wolf-death.png     --out assets/units/wolf --scale 9.8 --cell 100,64 --pick "death_S:0-3;death_E:4-7"

# Projectiles (hand-placed pixels, colors from art/v4/arrow.png)
mkdir -p assets/units/projectiles
python art/v4/make_arrow.py assets/units/projectiles/arrow.png

# Creeps (v4). Cave sheets are brighter than our art: tone-match the green-screen sheet first.
mkdir -p art/v4/tm
TM="python tools/art/tone_match.py --green --strength 0.7"
for f in bandit-walk bandit-attack bandit-death cave_troll-walk cave_troll-walk-b cave_troll-walk-s cave_troll-attack cave_troll-death; do
  [ -f art/v4/$f.png ] && $TM art/v4/$f.png art/v4/tm/$f.png
done
# Wraith rows redone 2026-11-29 came out lighter: match them to the original wraith sheet (keyed copy in refs/).
for f in wraith-walk-nenw wraith-attack-ne; do
  python tools/art/tone_match.py --green --strength 1.0 --ref art/v4/refs/wraith-tone.png art/v4/$f.png art/v4/tm/$f.png
done
# One cell height per unit for all anims (UnitView centres frames; feet stay on the same line).
# Attack/death sheets have 5 rows (S, SE, E, NE, N) or 2 rows (S, E); the game mirrors the rest.
A5="S:0-3;SE:4-7;E:8-11;NE:12-15;N:16-19"
pick5() { echo "$A5" | sed "s/\([A-Z]*\):/$1_\1:/g"; }
# bandit: basic melee swarmer (mountain cave), ~52 px
$S art/v4/tm/bandit-walk.png     --out assets/units/bandit --scale 5.2  --cell 64,64 --pick "$(pick walk)"
$S art/v4/tm/bandit-attack.png   --out assets/units/bandit --scale 5.56 --cell 72,64 --pick "$(pick5 attack)"
$S art/v4/tm/bandit-death.png --grid 4,2 --out assets/units/bandit --scale 10.5 --cell 72,64 --pick "death_S:0-3;death_E:4-7"
# cave_troll: slow brute (mountain cave), ~72 px tall, ~70 wide
# Walk redone 2026-11-29 (clear lumbering gait). Sheet a = rows S, SE, E (its S row turns to SE, unused);
# sheet b = rows NE, N, NE (third row redrawn NE, flipped for NW); sheet s = one S row, frames 1 and 3 clip
# at the top, so the cycle is 0, 1 and their mirror images (the troll is symmetric, legs then alternate).
$S art/v4/tm/cave_troll-walk.png   --out assets/units/cave_troll --scale 6.0  --cell 96,104 --min-h 150 --pick "walk_SE:4-7;walk_E:8-11"
$S art/v4/tm/cave_troll-walk-b.png --out assets/units/cave_troll --scale 6.8  --cell 96,104 --min-h 150 --pick "walk_NE:0-3;walk_N:4-7;walk_NW:8f,9f,10f,11f"
$S art/v4/tm/cave_troll-walk-s.png --out assets/units/cave_troll --scale 15.6 --cell 96,104 --min-h 150 --pick "walk_S:0,1,0f,1f"
$S art/v4/tm/cave_troll-attack.png --out assets/units/cave_troll --scale 3.84 --cell 96,104 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12,13,14,14;attack_N:16,17,18,18"
$S art/v4/tm/cave_troll-death.png --grid 4,2 --out assets/units/cave_troll --scale 8.6 --cell 96,104 --pick "death_S:0-3;death_E:4-7"
# skeleton: basic melee (graveyard), ~53 px
$S art/v4/skeleton-walk.png   --out assets/units/skeleton --scale 5.0  --cell 64,72 --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16,17,19,17;walk_NW:20-23;walk_W:24-27;walk_SW:28-31"
$S art/v4/skeleton-attack.png --out assets/units/skeleton --scale 5.56 --cell 80,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12,13,15,14;attack_N:18-21"
$S art/v4/skeleton-death.png --grid 4,2 --out assets/units/skeleton --scale 11.6 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# wraith: tougher ranged caster (graveyard), ~60 px, floats
# NE/NW walk rows of wraith-walk.png showed the face (side view): replaced by their own 2-row sheet (2026-11-29).
$S art/v4/wraith-walk.png   --out assets/units/wraith --scale 4.4  --cell 72,72 --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_N:16-19;walk_W:24-27;walk_SW:28-31"
$S art/v4/tm/wraith-walk-nenw.png --grid 4,2 --out assets/units/wraith --scale 11.4 --cell 72,72 --despeckle 6 --pick "walk_NE:0-3;walk_NW:4-7"
# attack_NE from its own row (the old one faced SE); frame 0 of that row faces the viewer, so it starts on frame 1.
$S art/v4/wraith-attack.png --out assets/units/wraith --scale 5.11 --cell 72,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_N:16-19"
$S art/v4/tm/wraith-attack-ne.png --grid 4,1 --out assets/units/wraith --scale 20.0 --cell 72,72 --despeckle 6 --pick "attack_NE:1,1,2,3"
$S art/v4/wraith-death.png --grid 4,2 --out assets/units/wraith --scale 10.5 --cell 72,72 --pick "death_S:0-3;death_E:4-7"

# Worker (town NPC, v4, from concept/Fearbane Town NPC Concept Art.png): builds and repairs, ~50 px (smaller than heroes).
# "work" = looping hammering. The model would not keep per-row facing on a 5-row sheet, so every direction
# except E is its own one-row sheet (ref: that walk row + the E work row); E comes from worker-work-a.png row 3.
# Scales differ per sheet because the one-row sheets are drawn much larger; each matches the walk height.
$S art/v4/worker-walk.png      --out assets/units/worker --scale 5.0  --cell 64,64 --min-h 120 --pick "$(pick walk)"
$S art/v4/worker-work-S.png    --out assets/units/worker --scale 21.0 --cell 80,64 --min-h 120 --pick "work_S:0-3"
$S art/v4/worker-work-SE-b.png --out assets/units/worker --scale 18.7 --cell 80,64 --min-h 120 --pick "work_SE:0-3"
$S art/v4/worker-work-a.png    --out assets/units/worker --scale 5.5  --cell 80,64 --min-h 120 --pick "work_E:8-11"
$S art/v4/worker-work-NE.png   --out assets/units/worker --scale 19.4 --cell 80,64 --min-h 120 --pick "work_NE:0-3"
$S art/v4/worker-work-N-b.png  --out assets/units/worker --scale 20.4 --cell 80,64 --min-h 120 --pick "work_N:0-3"
$S art/v4/worker-death.png --grid 4,2 --out assets/units/worker --scale 10.6 --cell 80,64 --pick "death_S:0-3;death_E:4-7"

# ---- Content 5 (2026-11-29, art/v5): priestess, mage, dire_wolf, wild_boar, ghoul, wolf_king, bandit_lord ----
# Sources, prompts and refs are in art/v5/. art/v5/fit_scale.py picks each sheet's scale so its body height
# matches the walk of the same direction (one-row sheets are drawn much larger than 8-row ones).
# Priestess (healer, Hero Units Concept Sheet). Cells 72 high: the sun-cross staff reaches above the hood.
# attack = two-handed staff strike; the 5-row attack sheet turned every row to SE, so S/E/NE/N are one-row sheets.
# cast = healing prayer with the staff lighting up (5-row sheet; its E row lost the staff, redone as one row).
$S art/v5/priestess-walk.png --out assets/units/priestess --scale 4.9 --cell 64,72 --pick "walk_S:1-4;walk_SE:5-8;walk_E:9-12;walk_NE:13-16;walk_N:17-20;walk_NW:21-24;walk_W:9f,10f,11f,12f;walk_SW:5f,6f,7f,8f"
$S art/v5/priestess-attack.png --isolate --out assets/units/priestess --scale 6.85 --cell 88,72 --pick "attack_SE:4-7"
$S art/v5/priestess-attack-S.png --grid 4,1 --isolate  --out assets/units/priestess --scale 20.3 --cell 88,72 --pick "attack_S:0-3"
$S art/v5/priestess-attack-E2.png --grid 4,1 --isolate --out assets/units/priestess --scale 17.3 --cell 88,72 --pick "attack_E:0-3"
$S art/v5/priestess-attack-NE.png --grid 4,1 --isolate --out assets/units/priestess --scale 17.1 --cell 88,72 --pick "attack_NE:0-3"
$S art/v5/priestess-attack-N.png --grid 4,1 --isolate  --out assets/units/priestess --scale 16.2 --cell 88,72 --pick "attack_N:0-3"
$S art/v5/priestess-cast.png --grid 5,5 --isolate --out assets/units/priestess --scale 5.8 --cell 64,72 --despeckle 4 --pick "cast_S:1,2,3,4;cast_SE:5,7,8,9;cast_NE:15-18;cast_N:19-22"
$S art/v5/priestess-cast-E.png --grid 4,1 --isolate --out assets/units/priestess --scale 19.3 --cell 64,72 --despeckle 4 --pick "cast_E:0-3"
$S art/v5/priestess-death.png --grid 4,2 --out assets/units/priestess --scale 12.2 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Mage (Hero Units II, purple robe): attack = fire bolt from the free hand. NE frame 12 has a doubled staff: starts on 13.
python art/v5/make_firebolt.py assets/units/projectiles/firebolt.png
$S art/v5/mage-walk.png   --out assets/units/mage --scale 4.9 --cell 64,72 --pick "$(pick walk)"
$S art/v5/mage-attack.png --isolate --out assets/units/mage --scale 5.77 --cell 80,72 --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:13,13,14,15;attack_N:16-19"
$S art/v5/mage-death.png --grid 4,2 --out assets/units/mage --scale 11.7 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Dire wolf (Forest Creature Concept, alpha): ~1.3x the wolf (side view ~92x54). The 8-row sheet only got E right
# (its S/N rows were static and far too tall, its SE/NE rows were side views, W/SW broken), so S, SE, NE, N
# and NW are one-row sheets. Scales differ per row on purpose: front/back views are scaled to ~56-58 px tall
# (the model draws them much taller than the side view; the old wolf shows that problem).
# NE/NW rows came out much whiter: tone-matched to the main dire wolf sheet (keyed copy in refs/).
mkdir -p art/v5/tm
for f in dire_wolf-walk-NE dire_wolf-walk-NW; do
  python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/dire_wolf-tone.png art/v5/$f.png art/v5/tm/$f.png
done
$S art/v5/dire_wolf-walk.png    --isolate --out assets/units/dire_wolf --scale 5.33 --cell 120,72 --pick "walk_E:12-15;walk_W:12f,13f,14f,15f"
$S art/v5/dire_wolf-walk.png    --isolate --out assets/units/dire_wolf --scale 6.76 --cell 120,72 --pick "walk_N:16-19"
$S art/v5/dire_wolf-walk-S.png   --grid 4,1 --isolate --out assets/units/dire_wolf --scale 22.6 --cell 120,72 --pick "walk_S:0-3"
$S art/v5/dire_wolf-walk-SE2.png --isolate --out assets/units/dire_wolf --scale 19.1 --cell 120,72 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/dire_wolf-walk-NE.png  --grid 4,1 --isolate --out assets/units/dire_wolf --scale 20.9 --cell 120,72 --pick "walk_NE:0-3"
$S art/v5/tm/dire_wolf-walk-NW.png  --grid 4,1 --isolate --out assets/units/dire_wolf --scale 19.0 --cell 120,72 --pick "walk_NW:0-3"
# Dire wolf bite: one-row sheets (SE and E sheets came back with 2 rows; the first row is used). The SE sheet is
# darker: tone-matched. First NE/N tries turned sideways or got ghost copies; NE2/N2 use the side-view bite as a
# motion reference only. N2 frames 1-3 lean toward NE (the model cannot draw a lunge straight away from us).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/dire_wolf-tone.png art/v5/dire_wolf-attack-SE.png art/v5/tm/dire_wolf-attack-SE.png
$S art/v5/dire_wolf-attack-S.png     --grid 4,1 --isolate --out assets/units/dire_wolf --scale 17.3 --cell 120,72 --pick "attack_S:0-3"
$S art/v5/tm/dire_wolf-attack-SE.png --isolate --out assets/units/dire_wolf --scale 10.5 --cell 120,72 --pick "attack_SE:0-3"
$S art/v5/dire_wolf-attack-E.png     --isolate --out assets/units/dire_wolf --scale 8.0  --cell 120,72 --pick "attack_E:0-3"
$S art/v5/dire_wolf-attack-NE2.png   --grid 4,1 --isolate --out assets/units/dire_wolf --scale 16.0 --cell 120,72 --pick "attack_NE:0-3"
$S art/v5/dire_wolf-attack-N2.png    --grid 4,1 --isolate --out assets/units/dire_wolf --scale 16.5 --cell 120,72 --pick "attack_N:0-3"
$S art/v5/dire_wolf-death.png --grid 4,2 --out assets/units/dire_wolf --scale 12.0 --cell 120,72 --pick "death_S:0-3;death_E:4-7"
# Wild boar (Forest Creature Concept): stocky charger, side view ~76x44 (wolf 71x40). Its W/SW walk rows came out
# two-headed (tusks at both ends): W/SW mirror E/SE. The S row is scaled a bit smaller (drawn too tall).
$S art/v5/wild_boar-walk.png --isolate --out assets/units/wild_boar --scale 5.0 --cell 100,64 --pick "walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_NW:20-23;walk_W:8f,9f,10f,11f;walk_SW:4f,5f,6f,7f"
$S art/v5/wild_boar-walk.png --isolate --out assets/units/wild_boar --scale 5.5 --cell 100,64 --pick "walk_S:0-3;walk_N:16-19"
# Boar gore: one-row sheets. SE has two faded ghost copies above (blobs 0, 1: skipped); NE came back with two rows
# of near-side views, row 2 (blobs 3-6) reads best as NE.
$S art/v5/wild_boar-attack-S.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 19.7 --cell 100,64 --despeckle 6 --pick "attack_S:0-3"
$S art/v5/wild_boar-attack-SE.png --isolate --out assets/units/wild_boar --scale 14.0 --cell 100,64 --despeckle 6 --pick "attack_SE:2-5"
$S art/v5/wild_boar-attack-E.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 9.6 --cell 100,64 --despeckle 6 --pick "attack_E:0-3"
$S art/v5/wild_boar-attack-NE.png --isolate --out assets/units/wild_boar --scale 11.6 --cell 100,64 --despeckle 6 --pick "attack_NE:3-6"
$S art/v5/wild_boar-attack-N.png  --grid 4,1 --isolate --out assets/units/wild_boar --scale 18.6 --cell 100,64 --despeckle 6 --pick "attack_N:0-3"
$S art/v5/wild_boar-death.png --grid 4,2 --out assets/units/wild_boar --scale 11.5 --cell 100,64 --pick "death_S:0-3;death_E:4-7"
# Ghoul (Graveyard Creature Compendium): fast hunched flesh-eater, ~46-48 px. The 8-row sheet drew almost every
# row as an E profile (3 frames per row): only E is used (frames 4, 5, 6, 5). S, SE, NE, N are one-row sheets;
# the NW sheet faced NE again, so it is flipped (own frames, not a mirror of the NE row). NE red is brighter: tone-matched.
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/ghoul-tone.png art/v5/ghoul-walk-NE.png art/v5/tm/ghoul-walk-NE.png
$S art/v5/ghoul-walk.png      --isolate --out assets/units/ghoul --scale 5.7  --cell 64,72 --pick "walk_E:4,5,6,5;walk_W:4f,5f,6f,5f"
$S art/v5/ghoul-walk-S.png    --grid 4,1 --isolate --out assets/units/ghoul --scale 24.5 --cell 64,72 --pick "walk_S:0-3"
$S art/v5/ghoul-walk-SE.png   --grid 4,1 --isolate --out assets/units/ghoul --scale 22.6 --cell 64,72 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/ghoul-walk-NE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 24.6 --cell 64,72 --pick "walk_NE:0-3"
$S art/v5/ghoul-walk-N.png    --grid 4,1 --isolate --out assets/units/ghoul --scale 24.1 --cell 64,72 --pick "walk_N:0-3"
$S art/v5/ghoul-walk-NW.png   --grid 4,1 --isolate --out assets/units/ghoul --scale 23.9 --cell 64,72 --pick "walk_NW:0f,1f,2f,3f"
# Ghoul claw lunge: one-row sheets (scales from the crouched last frame, nudged up since it crouches lower than
# the walk). N frame 0 faced the viewer: the N cycle is 3, 1, 2, 3. The death sheet has text labels (dropped by --min-h).
$S art/v5/ghoul-attack-S.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 18.5 --cell 80,72 --despeckle 6 --pick "attack_S:0-3"
$S art/v5/ghoul-attack-SE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 18.0 --cell 80,72 --despeckle 6 --pick "attack_SE:0-3"
$S art/v5/ghoul-attack-E.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 17.0 --cell 80,72 --despeckle 6 --pick "attack_E:0-3"
$S art/v5/ghoul-attack-NE.png --grid 4,1 --isolate --out assets/units/ghoul --scale 16.5 --cell 80,72 --despeckle 6 --pick "attack_NE:0-3"
$S art/v5/ghoul-attack-N.png  --grid 4,1 --isolate --out assets/units/ghoul --scale 17.0 --cell 80,72 --despeckle 6 --pick "attack_N:3,1,2,3"
$S art/v5/ghoul-death.png --isolate --min-h 150 --out assets/units/ghoul --scale 12.0 --cell 80,72 --pick "death_S:0-3;death_E:4-7"
# Wolf King (Boss Concept Art): ~2x the wolf (side view ~139x78 plus crown). One-row sheets per direction, poses
# copied from the dire wolf rows. E came as a 2x2 grid whose bottom row faced W (flipped). The first SE try was a
# brown side view (SE2 used); the NE row came out light grey (tone-matched); the NW row faced NE (flipped).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/wolf_king-tone.png art/v5/wolf_king-walk-NE.png art/v5/tm/wolf_king-walk-NE.png
$S art/v5/wolf_king-walk-E3.png  --grid 2,2 --isolate --out assets/units/wolf_king --scale 9.5  --cell 168,124 --pick "walk_E:0,1,2f,3f;walk_W:0f,1f,2,3"
$S art/v5/wolf_king-walk-S.png   --grid 4,1 --isolate --out assets/units/wolf_king --scale 15.4 --cell 168,124 --pick "walk_S:0-3"
$S art/v5/wolf_king-walk-SE2.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 12.2 --cell 168,124 --pick "walk_SE:0-3;walk_SW:0f,1f,2f,3f"
$S art/v5/tm/wolf_king-walk-NE.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 14.0 --cell 168,124 --pick "walk_NE:0-3"
$S art/v5/wolf_king-walk-N.png   --grid 4,1 --isolate --out assets/units/wolf_king --scale 15.3 --cell 168,124 --pick "walk_N:0-3"
$S art/v5/wolf_king-walk-NW.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 13.0 --cell 168,124 --pick "walk_NW:0f,1f,2f,3f"
# Wolf King mauling bite (one-row sheets; NE and N rear up in near-side view in frames 1-2: best of the tries).
# howl = "howl_S"/"howl_E" (2-row sheet; its E row came out brown: the whole sheet is tone-matched to the walk).
# The death sheet drew both rows from the side; row 1 is used as death_S. The fallen crown stays (--grid).
python tools/art/tone_match.py --green --strength 1.0 --ref art/v5/refs/wolf_king-tone.png art/v5/wolf_king-howl.png art/v5/tm/wolf_king-howl.png
$S art/v5/wolf_king-attack-S.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 14.5 --cell 168,124 --despeckle 8 --pick "attack_S:0-3"
$S art/v5/wolf_king-attack-SE.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 12.4 --cell 168,124 --despeckle 8 --pick "attack_SE:0-3"
$S art/v5/wolf_king-attack-E.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 9.6  --cell 168,124 --despeckle 8 --pick "attack_E:0-3"
$S art/v5/wolf_king-attack-NE.png --grid 4,1 --isolate --out assets/units/wolf_king --scale 12.2 --cell 168,124 --despeckle 8 --pick "attack_NE:0-3"
$S art/v5/wolf_king-attack-N.png  --grid 4,1 --isolate --out assets/units/wolf_king --scale 11.8 --cell 168,124 --despeckle 8 --pick "attack_N:0-3"
$S art/v5/tm/wolf_king-howl.png --grid 4,2 --out assets/units/wolf_king --scale 6.0 --cell 168,124 --despeckle 8 --pick "howl_S:0-3;howl_E:4-7"
$S art/v5/wolf_king-death.png --grid 4,2 --out assets/units/wolf_king --scale 5.8 --cell 168,124 --pick "death_S:0-3;death_E:4-7"
# Bandit Lord (Boss Concept Art): big armored outlaw leader with fur mantle, red cape and sword, ~72 px (1.25x hero).
$S art/v5/bandit_lord-walk.png --out assets/units/bandit_lord --scale 3.75 --cell 80,88 --pick "$(pick walk)"
# Bandit Lord sword chop: 5-row sheet for S, SE, NE (its E row faced the viewer, its N row barely moved): E and N are
# one-row sheets. In the E sheet frames 3 and 4 touch (sword tip): split_cols.py paints a small gap between them.
python art/v5/split_cols.py art/v5/bandit_lord-attack-E.png art/v5/tm/bandit_lord-attack-E.png 2490,960,2560,1060
$S art/v5/bandit_lord-attack.png --isolate --out assets/units/bandit_lord --scale 4.85 --cell 96,88 --pick "attack_S:0-3;attack_SE:4-7;attack_NE:12-15"
$S art/v5/tm/bandit_lord-attack-E.png --isolate --out assets/units/bandit_lord --scale 14.2 --cell 96,88 --pick "attack_E:0-3"
$S art/v5/bandit_lord-attack-N.png --grid 4,1 --isolate --out assets/units/bandit_lord --scale 14.2 --cell 96,88 --pick "attack_N:0-3"
$S art/v5/bandit_lord-death.png --grid 4,2 --out assets/units/bandit_lord --scale 8.4 --cell 96,88 --pick "death_S:0-3;death_E:4-7"
