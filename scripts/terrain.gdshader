// Terrain ground at the 1 px art standard: per world pixel, look up the material id
// (coarse id map, noise-jittered lookup = organic pixel-crisp edges) and sample that
// material's seamless 256x256 tile from the atlas with nearest filtering.
shader_type canvas_item;

uniform sampler2D ids : filter_nearest;
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
// This chunk's id texture: its top-left in world px from the map's top-left, and its size in px
// (scripts/terrain.gd splits the ground into chunks; positions stay global, so no seams).
uniform vec2 ids_origin = vec2(0.0);
uniform vec2 ids_px = vec2(1.0);
uniform float tile = 256.0;
uniform float n_mat = 11.0;
// Material ids (keep in sync with Terrain.gd).
const float GRASS = 0.0;
const float FLOWERS = 1.0;
const float WATER = 6.0;
const float COBBLE = 4.0;
const float COBBLE_WORN = 8.0;

float nz(vec2 p) {
	return texture(noise, p).r;
}

void fragment() {
	vec2 wp = ids_origin + floor(UV * ids_px);
	vec2 j1 = vec2(nz(wp / 900.0), nz(wp / 900.0 + vec2(0.37, 0.71))) - 0.5;
	vec2 j2 = vec2(nz(wp / 260.0 + 0.5), nz(wp / 260.0 + vec2(0.13, 0.29))) - 0.5;
	vec2 q = floor(wp + j1 * 26.0 + j2 * 9.0);
	float id = floor(texture(ids, (q - ids_origin + 0.5) / ids_px).r * 255.0 + 0.5);
	// Wildflower patches inside meadows.
	if (id == GRASS && nz(wp / 2400.0 + 0.3) > 0.62) {
		id = FLOWERS;
	}
	// Worn patches inside paved areas.
	if (id == COBBLE && nz(wp / 1800.0 + 0.6) > 0.6) {
		id = COBBLE_WORN;
	}
	vec2 tp = wp;
	if (id == WATER) {
		tp += floor(vec2(TIME * 6.0, TIME * 2.0));
	}
	vec2 m = mod(tp, tile);
	vec2 auv = vec2((id * tile + m.x + 0.5) / (tile * n_mat), (m.y + 0.5) / tile);
	vec3 c = texture(atlas, auv).rgb;
	// Low-frequency light/dark variation in 4 steps, hides tile repetition.
	float v = nz(wp / 3000.0 + 0.77);
	c *= 0.9 + floor(v * 4.0) / 4.0 * 0.2;
	// Meadow zones: darker lush grass and lighter dry/worn grass (stepped, pixel-art style).
	if (id == GRASS || id == FLOWERS) {
		float z = nz(wp / 1300.0 + vec2(0.21, 0.55)) * 0.65 + nz(wp / 420.0 + 0.4) * 0.35;
		if (z > 0.6) {
			c *= vec3(1.12, 1.1, 0.92);
		} else if (z > 0.54) {
			c *= vec3(1.05, 1.04, 0.96);
		} else if (z < 0.38) {
			c *= vec3(0.84, 0.88, 0.86);
		}
	}
	COLOR = vec4(c, 1.0);
}
