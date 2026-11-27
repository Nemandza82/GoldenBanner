// Emission layer of a building (scripts/building_lights.gd): the painted light pixels
// (<kind>_emit.png) drawn over the unlit base sprite, animated per light.
// data_tex (<kind>_emitmap.png): R = kind code (1 flame, 2 lantern, 3 window, 4 forge),
// G = light index (into level/seed), B = px above the flame bottom, A = inside a light zone.
// Everything stays pixel-crisp: distortion moves whole texels only.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D data_tex : filter_nearest;
// Current brightness per light (flicker * time of day); 0 = off.
uniform float level[32];
uniform float seed[32];
// Undoes the scene CanvasModulate tint so lit pixels keep their painted color at dusk/night.
uniform vec3 tint_comp = vec3(1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

int light_at(vec2 uv) {
	return int(texture(data_tex, uv).g * 255.0 + 0.5);
}

void fragment() {
	vec2 tsize = vec2(textureSize(TEXTURE, 0));
	vec2 px = 1.0 / tsize;
	vec4 d = texture(data_tex, UV);
	if (d.a < 0.5) {
		discard;
	}
	int code = int(d.r * 255.0 + 0.5);
	int idx = int(d.g * 255.0 + 0.5);
	float lv = level[idx];
	if (lv <= 0.001) {
		discard;
	}
	float sd = seed[idx];
	float t = TIME;
	vec4 c;
	if (code == 1) {
		// Flame: tongues sway sideways (more toward the tip) and lick 0-2 px upward;
		// a weak moment (low level) pulls the flame down by a pixel.
		float hgt = d.b * 255.0;
		// the whole flame leans (low frequency along the height, so no zigzag)
		float sway = vnoise(vec2(t * 5.0 + sd, hgt * 0.12 - t * 2.5)) * 2.0 - 1.0;
		float dx = round(sway * clamp(hgt * 0.2, 0.0, 1.3));
		float lick = vnoise(vec2(t * 8.5 + sd * 3.1, floor(UV.x * tsize.x) * 0.5));
		float dy = floor(lick * clamp(hgt * 0.25, 0.0, 1.8) + 0.25);
		dy -= step(lv, 0.86) * step(2.5, hgt);
		vec2 uv = UV + vec2(dx, dy) * px;
		c = texture(TEXTURE, uv);
		if (light_at(uv) != idx) {
			c.a = 0.0;
		}
		// moving hot/dim bands rising through the flame
		float n = vnoise(vec2(floor(UV.x * tsize.x) * 0.8 + sd, floor(UV.y * tsize.y) * 0.6 + t * 11.0));
		c.rgb *= lv * (0.78 + 0.44 * n);
		float hot = clamp((lv - 1.0) * 1.2 + (n - 0.6), 0.0, 0.45);
		c.rgb = mix(c.rgb, vec3(1.0, 0.92, 0.62), hot * smoothstep(0.5, 0.95, max(c.r, c.g)));
	} else if (code == 4) {
		// Forge: embers breathing slowly, patches brighten and fade on their own.
		c = texture(TEXTURE, UV);
		vec2 cell = floor(UV * tsize) * 0.3;
		float n = vnoise(cell + vec2(t * 0.9, t * 0.6 + sd));
		c.rgb *= lv * (0.72 + 0.55 * n);
	} else {
		// Windows and lanterns: steady; when dim the dark glass of the base shows through.
		c = texture(TEXTURE, UV);
		c.rgb *= max(lv, 0.75);
		c.a *= clamp(lv * 1.4, 0.0, 1.0);
	}
	COLOR = vec4(c.rgb * tint_comp, c.a);
}
