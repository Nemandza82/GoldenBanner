// Terrain ground at the 1 px art standard: per world pixel, look up the material id
// (coarse id map, noise-jittered lookup = organic pixel-crisp edges) and sample that
// material's seamless 256x256 tile from the atlas with nearest filtering.
// On top of the id map (docs/ART-STANDARD.md, "Teren"):
//  - edges are frayed in small pixel clusters (no smooth outlines),
//  - grass looks at its surroundings (16 id samples, 22 and 44 px away): moss and forest floor
//    bleed out of forests, lush moss grows along water and mud, worn grass frays out of
//    roads, town and dirt patches,
//  - meadows get stepped zones of dry grass, moss and wildflowers,
//  - water shows animated foam pixels along its banks,
//  - biome grounds (graveyard, mountain, swamp; Terrain._paint_biomes): graveyard ground gets
//    drifting low purple-grey mist, rock is broken up by gravel, bog gets moss cushions, swamp
//    water moves slowly with olive scum on its banks, shallows show ripple pixels; `dominant`
//    (the map's dominant biome) also turns meadow zones toward it.
shader_type canvas_item;

uniform sampler2D ids : filter_nearest;
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
// This chunk's id texture: its top-left in world px from the map's top-left, and its size in px
// (scripts/terrain.gd splits the ground into chunks; positions stay global, so no seams).
// Terrain.APRON must cover the largest lookup offset (jitter ~31 px + 44 px neighbour ring).
uniform vec2 ids_origin = vec2(0.0);
uniform vec2 ids_px = vec2(1.0);
uniform float tile = 256.0;
uniform float n_mat = 21.0;
// Map's dominant biome (Terrain.Biome): 0 none, 1 graveyard, 2 mountain, 3 swamp.
uniform int dominant = 0;
// Material ids (keep in sync with Terrain.Mat).
const float GRASS = 0.0;
const float FLOWERS = 1.0;
const float FOREST = 2.0;
const float DIRT = 3.0;
const float COBBLE = 4.0;
const float MUD = 5.0;
const float WATER = 6.0;
const float COBBLE_WORN = 8.0;
const float WORN_LIGHT = 9.0;
const float WORN_HEAVY = 10.0;
const float MOSS = 11.0;
const float GRASS_DRY = 12.0;
const float RUT = 13.0;
const float DEAD_GRASS = 14.0;
const float GRAVE_SOIL = 15.0;
const float ROCK = 16.0;
const float GRAVEL = 17.0;
const float BOG = 18.0;
const float SHALLOWS = 19.0;
const float BOG_WATER = 20.0;

float nz(vec2 p) {
	return texture(noise, p).r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float id_at(vec2 q) {
	return floor(texture(ids, (floor(q) - ids_origin + 0.5) / ids_px).r * 255.0 + 0.5);
}

void fragment() {
	vec2 wp = ids_origin + floor(UV * ids_px);
	vec2 j1 = vec2(nz(wp / 900.0), nz(wp / 900.0 + vec2(0.37, 0.71))) - 0.5;
	vec2 j2 = vec2(nz(wp / 260.0 + 0.5), nz(wp / 260.0 + vec2(0.13, 0.29))) - 0.5;
	// Small clusters (a few px): frayed, pixel-art edges between materials.
	vec2 j3 = vec2(nz(wp / 45.0 + 0.17), nz(wp / 45.0 + vec2(0.61, 0.27))) - 0.5;
	vec2 q = floor(wp + j1 * 26.0 + j2 * 9.0 + j3 * 9.0);
	float id = id_at(q);
	// Dither value per 2x2 px cluster and an organic patch noise (~8 px blobs).
	float h = hash(floor(wp / 2.0));
	float blob = nz(wp / 70.0 + vec2(0.9, 0.3));
	float tint_lush = 0.0;
	// Meadow zone brightness: +1 dry grass, ~+0.6 flowers, -1 moss hollow.
	float zone = 0.0;
	if (id == GRASS) {
		float nf = 0.0;
		float nw = 0.0;
		float nd = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854 + 0.3;
			vec2 d = vec2(cos(a), sin(a) * 0.7);
			for (int k = 1; k <= 2; k++) {
				float w = k == 1 ? 1.5 : 1.0;
				float m = id_at(q + d * 22.0 * float(k));
				nf += m == FOREST ? w : 0.0;
				nw += (m == WATER || m == MUD || m == BOG || m == SHALLOWS || m == BOG_WATER) ? w : 0.0;
				nd += (m == DIRT || m == WORN_HEAVY || m == RUT || m == GRAVEL || m == GRAVE_SOIL) ? w : 0.0;
			}
		}
		nf /= 20.0;
		nw /= 20.0;
		nd /= 20.0;
		float b = (blob - 0.5) * 0.7;
		float tf = nf * 1.7 + b;
		float tw = nw * 1.6 + b;
		float td = nd * 1.5 + b * 0.8;
		if (tf > 0.62) {
			id = FOREST;
		} else if (tf > 0.2) {
			id = h < (tf - 0.2) / 0.42 + 0.35 ? MOSS : GRASS;
			if (tf > 0.45 && h < 0.18) {
				id = FOREST;
			}
		} else if (tw > 0.22) {
			id = h < (tw - 0.22) * 3.0 + 0.4 ? MOSS : GRASS;
			tint_lush = 1.0;
		} else if (td > 0.5) {
			id = WORN_HEAVY;
		} else if (td > 0.16) {
			id = h < (td - 0.16) / 0.34 + 0.25 ? WORN_LIGHT : GRASS;
		} else {
			// Meadow zones: dry grass, moss hollows and wildflower patches (stepped).
			float dry = nz(wp / 1700.0 + vec2(0.12, 0.83)) * 0.75 + blob * 0.25;
			float wet = nz(wp / 800.0 + vec2(0.44, 0.07)) * 0.8 + blob * 0.2;
			// Dominant biome: dry zones go dead (graveyard) or stony (mountain), wet ones boggy (swamp).
			float dry_mat = dominant == 1 ? DEAD_GRASS : GRASS_DRY;
			if (dry > 0.56) {
				id = (dry > 0.6 || h < 0.5) ? dry_mat : GRASS;
				if (dominant == 2 && dry > 0.6 && h < 0.22) {
					id = GRAVEL;
				}
				zone = dry > 0.6 ? 1.0 : 0.5;
			} else if (wet < 0.32) {
				id = (wet < 0.29 || h < 0.5) ? MOSS : GRASS;
				if (dominant == 3 && wet < 0.27 && h < 0.45) {
					id = BOG;
				}
				zone = wet < 0.29 ? -1.0 : -0.5;
			} else if (nz(wp / 2400.0 + 0.3) > 0.58) {
				id = FLOWERS;
				zone = 0.6;
			}
		}
	}
	// Biome grounds: small variation inside the regions.
	if (id == DEAD_GRASS && blob < 0.3 && h < 0.45) {
		id = GRAVE_SOIL;
	} else if (id == ROCK && nz(wp / 300.0 + vec2(0.31, 0.62)) < 0.38) {
		id = GRAVEL;
	} else if (id == BOG && blob > 0.64) {
		id = MOSS;
		tint_lush = 1.0;
	}
	// Worn patches inside paved areas.
	if (id == COBBLE && nz(wp / 1800.0 + 0.6) > 0.6) {
		id = COBBLE_WORN;
	}
	float foam = 0.0;
	float bogw = id == BOG_WATER ? 1.0 : 0.0;
	vec2 tp = wp;
	if (id == WATER || id == BOG_WATER) {
		// Swamp water creeps slowly; its bank foam is sparse olive scum.
		tp += bogw > 0.5 ? floor(vec2(TIME * 1.2, TIME * 0.5)) : floor(vec2(TIME * 6.0, TIME * 2.0));
		// Bank foam: water pixels close to the shore sparkle in moving 2 px clusters.
		// Foam gathers in patches (slowly drifting noise), not as an even outline.
		float near = 0.0;
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472;
			vec2 d = vec2(cos(a), sin(a) * 0.7);
			near += id_at(q + d * 4.0) != id ? 1.0 : 0.0;
			near += id_at(q + d * 9.0) != id ? 0.4 : 0.0;
		}
		if (near > 0.0) {
			float patch = nz(wp / 120.0 + vec2(TIME * 0.004, TIME * 0.002));
			float fh = hash(floor((wp + floor(vec2(TIME * 5.0, TIME * 1.5))) / 2.0));
			float k = near * (0.1 - bogw * 0.04) * smoothstep(0.42, 0.62, patch);
			foam = fh < k ? 1.0 : (fh < k * 2.0 ? 0.45 : 0.0);
		}
	}
	vec2 m = mod(tp, tile);
	vec2 auv = vec2((id * tile + m.x + 0.5) / (tile * n_mat), (m.y + 0.5) / tile);
	vec3 c = texture(atlas, auv).rgb;
	// Low-frequency light/dark variation in 4 steps, hides tile repetition.
	float v = nz(wp / 3000.0 + 0.77);
	c *= 0.9 + floor(v * 4.0) / 4.0 * 0.2;
	// Meadow zones: darker lush grass and lighter dry/worn grass (stepped, pixel-art style).
	if (id == GRASS || id == FLOWERS || id == GRASS_DRY || id == MOSS || id == DEAD_GRASS || id == BOG) {
		float z = nz(wp / 1300.0 + vec2(0.21, 0.55)) * 0.65 + nz(wp / 420.0 + 0.4) * 0.35;
		if (z > 0.6) {
			c *= vec3(1.12, 1.1, 0.92);
		} else if (z > 0.54) {
			c *= vec3(1.05, 1.04, 0.96);
		} else if (z < 0.38) {
			c *= vec3(0.84, 0.88, 0.86);
		}
	}
	if (zone > 0.0) {
		c *= mix(vec3(1.0), vec3(1.2, 1.16, 1.0), zone);
	} else if (zone < 0.0) {
		c *= mix(vec3(1.0), vec3(0.78, 0.84, 0.8), -zone);
	}
	if (tint_lush > 0.0) {
		c *= vec3(0.9, 1.0, 0.9);
	}
	c = mix(c, mix(vec3(0.56, 0.64, 0.66), vec3(0.34, 0.36, 0.2), bogw), foam * 0.75);
	// Shallows: sparse slow ripple pixels (2 px clusters) so the walkable water reads as water.
	if (id == SHALLOWS) {
		// Murky film over the mud bottom, darker in slowly drifting patches.
		float film = nz(wp / 140.0 + vec2(TIME * 0.003, 0.5));
		c = mix(c, vec3(0.12, 0.15, 0.12), film > 0.55 ? 0.5 : 0.36);
		float rh = hash(floor((wp + floor(vec2(TIME * 2.0, TIME * 0.7))) / 2.0));
		float rp = nz(wp / 90.0 + vec2(TIME * 0.006, 0.0));
		if (rh < 0.035 * smoothstep(0.45, 0.65, rp)) {
			c = mix(c, vec3(0.42, 0.46, 0.4), 0.6);
		}
	}
	// Ground mist over graveyard and swamp ground: slowly drifting, in 3 flat steps (pixel art).
	if (id == DEAD_GRASS || id == GRAVE_SOIL || id == BOG || id == BOG_WATER || id == SHALLOWS) {
		float mist = nz(wp / 520.0 + vec2(TIME * 0.0035, TIME * 0.0012)) * 0.7 + nz(wp / 150.0 + vec2(TIME * 0.009, 0.2)) * 0.3;
		float ms = floor(clamp((mist - 0.5) * 6.0, 0.0, 3.0)) / 3.0;
		bool grave = id == DEAD_GRASS || id == GRAVE_SOIL;
		// Graveyard ground is a touch colder and violet (the concept's haze, toned down).
		if (grave) {
			c *= vec3(0.92, 0.88, 0.98);
		}
		vec3 mc = grave ? vec3(0.34, 0.32, 0.41) : vec3(0.27, 0.31, 0.25);
		c = mix(c, mc, ms * 0.42);
	}
	COLOR = vec4(c, 1.0);
}
