#!/usr/bin/env bash
# Re-exports all unit frames from the AI sheets into assets/units/<unit>/.
# Frame picks reference blob indices printed by: slice_sheet.py <sheet> --index <contact.png>
# Missing directions are resolved in-game (mirror W<->E etc., or nearest available direction).
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
rm -rf assets/units && mkdir -p assets/units

# Warrior
$S art/radovan/2d/walk-a.png   --out assets/units/warrior --scale 4.5  --cell 64,64 \
  --pick "walk_N:0-3;walk_S:4-7;walk_E:8-11;walk_W:12-15;walk_NW:16-18;walk_NE:19-21;walk_SE:22-24;walk_SW:25-27"
$S art/radovan/2d/attack-a.png --out assets/units/warrior --scale 4.75 --cell 64,64 \
  --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_N:16-19;attack_W:8f,9f,10f,11f;attack_SW:4f,5f,6f,7f"
$S art/radovan/2d/death-a.png  --out assets/units/warrior --scale 4.7  --cell 64,64 \
  --pick "death_S:0-3"

# Ranger
$S art/ranger/2d/walk-a.png    --out assets/units/ranger --scale 4.8  --cell 64,64 \
  --pick "walk_S:0-3;walk_SE:4-7;walk_E:8-11;walk_NE:12-15;walk_N:16-19;walk_NW:20-23;walk_W:24-27;walk_SW:28-31"
$S art/ranger/2d/attack-a.png  --out assets/units/ranger --scale 4.8  --cell 64,64   --pick "attack_S:0-3;attack_SE:4-7;attack_E:8-11;attack_NE:12-15;attack_N:16-19;attack_NW:20-23;attack_W:8f,9f,10f,11f;attack_SW:28-31"
$S art/ranger/2d/death-a.png   --out assets/units/ranger --scale 13.7 --cell 64,64 --min-h 150   --pick "death_S:0-3"

# Wolf
$S art/wolf/2d/walk-a.png      --out assets/units/wolf --scale 4.5 --cell 100,64 \
  --pick "walk_N:0-3;walk_S:8-11;walk_E:22,23,24,18;walk_W:16,17,19,20;walk_NW:28-30;walk_NE:31-33;walk_SE:34-36;walk_SW:37-39"
$S art/wolf/2d/attack-a.png    --out assets/units/wolf --scale 4.5 --cell 100,64 \
  --pick "attack_W:0-3;attack_E:0f,1f,2f,3f;attack_N:16-19"
$S art/wolf/2d/death-a.png     --out assets/units/wolf --scale 4.3 --cell 100,64 \
  --pick "death_S:0-3;death_E:10,12,13,14;death_W:10f,12f,13f,14f"
