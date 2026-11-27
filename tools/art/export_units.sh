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

# Rogue
$S art/v3/rogue-walk.png     --out assets/units/rogue --scale 5.3 --cell 64,64 --pick "$(pick walk)"
if [ -f art/v3/rogue-attack.png ]; then
  $S art/v3/rogue-attack.png --out assets/units/rogue --scale 4.8 --cell 72,64 --pick "attack_E:0-3"
fi
if [ -f art/v3/rogue-death.png ]; then
  $S art/v3/rogue-death.png  --out assets/units/rogue --scale 10.6 --cell 80,64 --pick "death_S:0,1,3,4;death_SE:6-9"
fi

# Wolf
$S art/v3/wolf-walk.png      --out assets/units/wolf --scale 4.0  --cell 100,64 --pick "$(pick walk)"
$S art/v3/wolf-attack.png    --out assets/units/wolf --scale 4.2  --cell 100,64 --pick "attack_E:24,25,29,28;attack_N:16,17,19,17;attack_S:0"
$S art/v3/wolf-death.png     --out assets/units/wolf --scale 9.8 --cell 100,64 --pick "death_S:0-3;death_E:4-7"
