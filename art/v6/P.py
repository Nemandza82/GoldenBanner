"""Prompt builders for art/v6 (one row per direction etc.). Used by art/v6/make_prompts.py."""
DIRTXT = {
    "S": "SOUTH, toward the viewer (front view)",
    "SE": "SOUTH-EAST, toward the lower right (three-quarter front view: face and chest turned to the lower right)",
    "E": "EAST, to the right (true side profile, facing right)",
    "NE": "NORTH-EAST, away from the viewer toward the upper right (three-quarter back view: we see the back and the right side, the face is hidden)",
    "N": "NORTH, away from the viewer (back view: we see only the back, no face)",
    "NW": "NORTH-WEST, away from the viewer toward the upper left (three-quarter back view: we see the back and the left side, the face is hidden)",
    "SW": "SOUTH-WEST, toward the lower left (three-quarter front view: face and chest turned to the lower left)",
    "W": "WEST, to the left (true side profile, facing left)",
}
TAIL = ("Background: perfectly flat solid pure green (#00FF00), no gradient, no ground shadows, no grass, no motion lines. "
        "No text or labels. Only the {n} sprites on green.")
def J(f):
    return chr(10).join(f) if isinstance(f, list) else f

STYLE = ("Pixel-art style, dark outline and pixel size of the concept sprites, muted dark-medieval colors. "
         "Soft light from the front-right.")

def walk_row(name, d, desc, gait, tmpl="grey figure", refs_txt="", view="", verb="walking", extra=""):
    return f"""Image 1 is one row of 4 frames of a {tmpl} {verb}, facing {DIRTXT[d]} (label on the left). Use it ONLY for the facing direction, camera angle and spacing; ignore its colors, design and species.
{refs_txt}

Draw ONE row of 4 frames: the {name} {verb}, facing {DIRTXT[d]} in EVERY frame, exactly the facing and camera angle of image 1 (never turn it to another direction).
{desc}
{gait}
{view}
{extra}
Same {name}, same size and colors in all 4 frames, no two frames identical. {STYLE}
{TAIL.format(n=4)}"""

def act_row(name, d, desc, frames, refs_txt, tmpl_txt, what="ATTACK", extra=""):
    frames = J(frames)
    return f"""Image 1 is one row of 4 frames of our {name} {tmpl_txt}, facing {DIRTXT[d]} (label on the left). Use it for the facing direction, camera angle, design, colors and size.
{refs_txt}

Draw ONE row of 4 frames: the {name}'s {what}, facing {DIRTXT[d]} in EVERY frame, exactly the facing and camera angle of image 1 (never turn it to another direction, never mirror it):
{frames}
{extra}
Same {name}, same size, design and colors as image 1 ({desc}). Keep its exact pixel-art style, palette, outline and pixel size.
{TAIL.format(n=4)}"""

def death2(name, desc, frames, refs_txt):
    frames = J(frames)
    return f"""Image 1 shows our {name} walking in two rows: row 1 faces SOUTH (toward the viewer), row 2 faces EAST (side profile, facing right).
{refs_txt}

Create a NEW sprite sheet with TWO rows of 4 frames, same {name} size, design and style as image 1. Row 1 faces south (toward the viewer), row 2 faces east (side view, facing right):
a DEATH animation: {frames}
Same {name} in every frame ({desc}). Keep its exact pixel-art style, palette, outline and pixel size.
Background: perfectly flat solid pure green (#00FF00), no gradient, no ground shadows, no blood pool. No text. Only the 8 sprites on green."""

def walk8(name, desc, gait, refs_txt, notes):
    return f"""Image 1 is a grey LAYOUT TEMPLATE for a pixel-art walking sprite sheet: 8 rows, one row per facing direction (labels on the left say the direction), 4 frames per row. It only shows layout, facing and pose; ignore its grey colors and its daggers.
{refs_txt}

Redraw image 1 keeping EXACTLY the same layout, rows, facing directions, sizes and spacing, but replace the character in every frame with this {name}, in full color:
{desc}
{gait}
{notes}
{STYLE}
Background: perfectly flat solid pure green (#00FF00), no gradient, no ground shadows. Remove all text and labels. Only the sprites on green."""

def act5(name, desc, frames, refs_txt, what, extra=""):
    frames = J(frames)
    return f"""Image 1 is a pixel-art walking sprite sheet of our {name}: 5 rows, one row per facing direction (labels on the left say the direction), 4 frames per row.
{refs_txt}

Create a NEW sprite sheet with EXACTLY the same layout as image 1: the same 5 rows in the same order, the same facing direction in each row (SOUTH toward the viewer, SOUTH-EAST down-right, EAST right side profile, NORTH-EAST up-right back three-quarter, NORTH away from the viewer), 4 frames per row, same character size and spacing.
Each row is now the {name}'s {what} toward that row's facing direction:
{frames}
The {name} keeps facing the row's direction in all 4 frames (never turn to another direction). For the NORTH rows we see the back; EAST is a side profile.
{extra}
Same character in every frame ({desc}). Keep the exact pixel-art style, palette, outline, pixel size and character design of image 1.
Background: perfectly flat solid pure green (#00FF00), no gradient, no ground shadows, no motion lines. Remove all text and labels. Only the sprites on green."""
