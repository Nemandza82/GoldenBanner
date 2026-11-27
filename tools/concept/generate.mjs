// Generates concept "fake screenshots" of the game with Nano Banana 2 (Gemini image model).
// Usage: [STYLE=retro|modern|indie-pixel|indie-lowpoly|indie-voxel|indie-woodcut|
//         y2k-prerender|y2k-realtime|y2k-painted|y2k-dark] node tools/concept/generate.mjs [shotId ...]   (needs GEMINI_API_KEY in env)
// Output: concept/<shotId>[-retro].png
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { savePng } from '../art/save_png.mjs';

const MODEL = 'gemini-3.1-flash-image-preview';
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const OUT = path.join(ROOT, 'concept');

// Round 1 (rejected: looked like a modern mobile game).
const STYLE_MODERN = `In-game screenshot of an original isometric fantasy kingdom-management PC game, 16:9.
Art style: stylized hand-painted 3D, chunky exaggerated shapes, slightly crooked cartoon proportions,
hand-painted textures, warm saturated palette, soft ambient occlusion, readable silhouettes,
fixed isometric camera at about 35 degrees elevation. Polished, cohesive, like a finished commercial game.
No text logos, no watermarks, no recognizable characters or branding from existing games.`;

// Round 2: late-90s / ~2000 PC look.
const STYLE_RETRO = `Authentic in-game screenshot of an original isometric fantasy kingdom-management PC game
released around 1999-2001, captured at 800x600 resolution, 4:3.
Look of that era: pre-rendered 3D sprites made in late-90s 3D software, slightly plasticky CG shading,
harsh single-direction lighting, baked shadows, low-resolution grainy textures, muted earthy and slightly
muddy colors, subtle 16-bit color dithering, some jagged edges, no bloom, no depth of field,
no modern post-processing. Units are tiny (about 25 pixels tall). Terrain is a tiled isometric grass
texture with visible repetition. Heavy, chunky UI frame occupying the bottom and side of the screen,
made of carved stone and dark wood with beveled edges, small pixelated icons and pixel-font numbers.
It must NOT look like a modern mobile game: no thick outlines, no glossy cartoon style, no vibrant
saturated colors. No text logos, no watermarks, no recognizable characters or branding from existing games.`;

// Round 3: lo-fi indie variants. Deliberately rough, made-by-a-tiny-team look.
const INDIE_COMMON = `It must look like a small independent game made by one or two people: charming but
technically rough and low-fidelity. NOT a polished AAA or mobile look: no glossy shading, no bloom,
no thick cartoon outlines, no vibrant oversaturated colors. Isometric camera about 30-35 degrees.
Units are tiny. No text logos, no watermarks, no recognizable characters or branding from existing games.
Any UI text is illegible placeholder squiggles or tiny pixel glyphs.`;

const STYLE_INDIE_PIXEL = `In-game screenshot of an original isometric fantasy kingdom-management indie game, 4:3.
Art style: isometric pixel art rendered at about 320x240 and upscaled with hard nearest-neighbour pixels,
limited palette of about 32 muted earthy colors, ordered dithering in shadows and sky, characters about
16 pixels tall with 2-3 frame-looking poses, simple flat tile terrain with visible grid repetition.
Small chunky pixel UI panels with a dark wood texture.
${INDIE_COMMON}`;

const STYLE_INDIE_LOWPOLY = `In-game screenshot of an original isometric fantasy kingdom-management indie game, 4:3.
Art style: deliberately retro low-poly 3D imitating late-90s home console hardware: very few polygons,
blurry low-resolution textures with visible warping, flat or vertex-colored lighting, slightly wobbly
geometry, low internal resolution (about 320x240) with chunky upscaled pixels, distance fog, color banding
and light dithering. Simple boxy UI with a low-res bitmap font look.
${INDIE_COMMON}`;

const STYLE_INDIE_VOXEL = `In-game screenshot of an original isometric fantasy kingdom-management indie game, 4:3.
Art style: small isometric voxel diorama, everything built from visible cubes, rough low-detail models,
muted earthy palette, simple baked ambient occlusion, slightly noisy low-res render with mild pixelation,
blocky trees, blocky buildings, tiny blocky characters. Minimal flat UI panels in dark wood colors.
${INDIE_COMMON}`;

const STYLE_INDIE_WOODCUT = `In-game screenshot of an original isometric fantasy kingdom-management indie game, 4:3.
Art style: 2D in the look of an old folk woodcut / linocut print: rough black ink lines, hatching for
shadows, very limited palette (off-white paper, black, ochre, brick red, muted green), visible paper grain,
slightly uneven hand-carved shapes, flat color fills that do not perfectly match the lines. Folk embroidery
motifs on UI borders. Characters are tiny, stiff, naive figures. Low resolution and a bit crude.
${INDIE_COMMON}`;

// Round 4: 1998-2002 PC look (round 2 read as early 90s), higher camera.
const Y2K_COMMON = `Era details: 1024x768 resolution, 32-bit color, NO dithering, NO heavy grain, clean but
dated rendering. Camera: high top-down view at about 55-60 degrees elevation, looking down more steeply
than classic isometric, the ground fills almost the whole screen, no sky visible. Units are small
(about 30 pixels tall) with health bars. Chunky beveled UI frame typical of that era.
It must NOT look like a modern game: no bloom, no depth of field, no modern post-processing, no glossy
cartoon style. No text logos, no watermarks, no recognizable characters or branding from existing games.
All UI text is illegible placeholder squiggles, no readable words.`;

const STYLE_Y2K_PRERENDER = `Authentic in-game screenshot of an original fantasy kingdom-management PC game released in 2001.
Art style: high-quality pre-rendered 3D sprites from the late 90s, crisp detailed textures, soft baked
shadows and ambient occlusion, rich but natural colors, lush detailed terrain with grass, dirt paths
and small props, smooth transitions between terrain tiles.
${Y2K_COMMON}`;

const STYLE_Y2K_REALTIME = `Authentic in-game screenshot of an original fantasy kingdom-management PC game released in 2002,
one of the first in its genre with a fully real-time 3D engine.
Art style: early real-time 3D: low-to-mid polygon models, slightly blurry stretched textures on terrain,
simple per-vertex lighting, round blob shadows under units, sharp polygonal silhouettes on trees and rocks,
slightly plastic-looking materials, a bit of distance haze.
${Y2K_COMMON}`;

const STYLE_Y2K_PAINTED = `Authentic in-game screenshot of an original fantasy kingdom-management PC game released in 1999.
Art style: richly hand-painted 2D backgrounds and buildings in high detail, like a digital painting
made for a late-90s PC role-playing/strategy game, soft painted lighting, warm natural palette,
small pre-rendered 3D character sprites placed on top of the painted world.
${Y2K_COMMON}`;

const STYLE_Y2K_DARK = `Authentic in-game screenshot of an original dark fantasy kingdom-management PC game released in 2000.
Art style: moody pre-rendered 3D with gritty realistic textures, desaturated cold palette, overcast dusk
lighting, mist between trees, torches and spell effects as the brightest light sources, mud and wet
stone, a grim medieval atmosphere.
${Y2K_COMMON}`;

// Round 5: the dark style (user's pick) with a classic RTS camera.
const STYLE_Y2K_DARK_RTS = `Authentic in-game screenshot of an original dark fantasy real-time strategy /
kingdom-management PC game released in 2000.
Art style: moody pre-rendered 3D with gritty realistic textures, desaturated cold palette, overcast
lighting, mist, torches and spell effects as the brightest light sources, mud and wet stone,
a grim medieval atmosphere.
Camera: classic RTS view, high and zoomed out, about 60 degrees elevation, looking steeply down at a
wide area of the map. The ground fills the whole screen, NO horizon and NO sky. Many tiny units
(about 15-20 pixels tall) with small health bars, buildings are small relative to the screen.
Era details: 1024x768, 32-bit color, dated pre-rendered look of that year, no modern lighting.
Chunky beveled UI frame of carved dark stone and iron: resource bar on top, minimap bottom-left,
hero portraits on the left, a command panel at the bottom.
It must NOT look like a modern game: no bloom, no depth of field, no modern post-processing.
No text logos, no watermarks, no recognizable characters or branding from existing games.
All UI text is illegible placeholder squiggles, no readable words.`;

const STYLES = { modern: { text: STYLE_MODERN, aspect: '16:9', suffix: '' },
  'y2k-dark-rts': { text: STYLE_Y2K_DARK_RTS, aspect: '4:3', suffix: '-y2k-dark-rts' },
  'y2k-prerender': { text: STYLE_Y2K_PRERENDER, aspect: '4:3', suffix: '-y2k-prerender' },
  'y2k-realtime': { text: STYLE_Y2K_REALTIME, aspect: '4:3', suffix: '-y2k-realtime' },
  'y2k-painted': { text: STYLE_Y2K_PAINTED, aspect: '4:3', suffix: '-y2k-painted' },
  'y2k-dark': { text: STYLE_Y2K_DARK, aspect: '4:3', suffix: '-y2k-dark' },
  retro: { text: STYLE_RETRO, aspect: '4:3', suffix: '-retro' },
  'indie-pixel': { text: STYLE_INDIE_PIXEL, aspect: '4:3', suffix: '-indie-pixel' },
  'indie-lowpoly': { text: STYLE_INDIE_LOWPOLY, aspect: '4:3', suffix: '-indie-lowpoly' },
  'indie-voxel': { text: STYLE_INDIE_VOXEL, aspect: '4:3', suffix: '-indie-voxel' },
  'indie-woodcut': { text: STYLE_INDIE_WOODCUT, aspect: '4:3', suffix: '-indie-woodcut' } };
const STYLE = STYLES[process.env.STYLE || 'retro'];

const WORLD = {
  a: `Setting: classic colorful storybook medieval fantasy - timber-frame houses with red shingle roofs,
stone castle with banners, green meadows, dark forest edges.`,
  b: `Setting: fantasy inspired by Slavic and Balkan folklore - wooden houses with carved gables and
steep shingle roofs, stone monastery-like keep with arched windows, wattle fences, haystacks,
birch and oak forests, folk embroidery patterns on banners and clothing. Monsters from folklore:
forest spirits, giant wolves, dragon-like serpent (aždaja) in a cave.`,
};

const SCENES = {
  town: `Scene: a growing town seen from above. A central keep, a warriors' guild hall, a rangers' lodge,
a blacksmith with glowing forge, a market square. Tiny heroes (about 1/20 of screen height) walk
around on their own. Fog of war darkens the map edges. A golden bounty flag stands near the forest edge.
Game UI: top bar with gold counter and icons, bottom-right minimap, bottom panel with build buttons
as painted icons (all text as illegible placeholder squiggles).`,
  lair: `Scene: a fight at a monster lair outside the town. A group of small heroes (warrior with shield,
archer, robed mage casting a blue spell, priest healing) attack monsters pouring from a dark cave.
A large glowing golden bounty flag with a coin pouch marks the cave. Health bars over units,
spell effects, sparks. Game UI: top gold bar, minimap, small portraits of heroes on the left
(placeholder squiggles instead of text).`,
  hero: `Scene: the player clicked a hero in town. The world is visible in the background, slightly dimmed.
On the left a large ornate hand-painted UI panel with a character portrait, level badge, health bar,
equipment slots, and personality traits shown as icons (greed, bravery). The hero stands highlighted
in the world near a tavern. Painted wood-and-gold UI frame matching the art style
(placeholder squiggles instead of text).`,
};

Object.assign(SCENES, {
  siege: `Scene: night attack on the town. A walled wooden town with a stone keep is lit by torches and
burning roofs. Packs of wolves and forest creatures pour out of the dark forest toward the palisade,
small groups of heroes rush out of guild halls to defend on their own. A golden bounty flag hangs over
the largest monster. Fire glow, smoke, rain.`,
  winter: `Scene: deep winter. Snow-covered town with smoking chimneys, frozen river, dark pine forest.
Heroes march in a loose column along a snowy road toward a bounty flag at a ruined watchtower where
ice creatures gather. Footprints in snow, cold blue light, snowfall.`,
  keep: `Scene: the player's stronghold seen from above. A stone keep with wooden walls, a warriors' guild,
an archers' lodge, a mages' tower, a blacksmith with glowing forge, a tavern and a market square.
Dozens of tiny heroes and townsfolk move around on their own. Construction site with scaffolding
at one edge. Fog of war covers the map edges.`,
});

const SHOTS = Object.fromEntries(
  Object.entries(SCENES).flatMap(([scene, desc]) =>
    Object.entries(WORLD).map(([w, world]) => [`${scene}-${w}`, `${STYLE.text}\n\n${world}\n\n${desc}`])));

async function generate(id, prompt, key) {
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: { responseModalities: ['IMAGE'], imageConfig: { aspectRatio: STYLE.aspect } },
      }),
    });
  if (!res.ok) throw new Error(`${id}: HTTP ${res.status} ${(await res.text()).slice(0, 300)}`);
  const json = await res.json();
  const part = json.candidates?.[0]?.content?.parts?.find(p => p.inlineData);
  if (!part) throw new Error(`${id}: no image in response ${JSON.stringify(json).slice(0, 300)}`);
  const file = path.join(OUT, `${id}${STYLE.suffix}.png`);
  await savePng(file, part.inlineData);
  return file;
}

const key = process.env.GEMINI_API_KEY;
if (!key) { console.error('GEMINI_API_KEY nije postavljen.'); process.exit(1); }
await mkdir(OUT, { recursive: true });
const ids = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(SHOTS);
const results = await Promise.allSettled(ids.map(id => generate(id, SHOTS[id], key)));
results.forEach((r, i) => console.log(r.status === 'fulfilled' ? `OK   ${r.value}` : `FAIL ${ids[i]}: ${r.reason.message}`));
