shader_type canvas_item;
// Waving pole flag (scripts/building_flags.gd). The cloth is a region of <key>_flags.png; every
// output pixel samples the cloth shifted by WHOLE pixels, so the flag stays crisp pixel art.
// A sine wave travels from the pole to the tip; the swing grows with the distance from the pole
// (the cloth is fixed at the pole). The tip also flutters toward the pole a little.

uniform vec4 cloth;               // cloth rect in texture px: x0, y0, x1, y1
uniform float pole_x;             // pole column in texture px
uniform float dir = 1.0;          // 1: cloth flies right of the pole, -1: left
uniform float amp = 1.6;          // vertical swing at the tip (px)
uniform float wavelength = 16.0;  // px along the cloth
uniform float speed = 1.0;        // waves per second
uniform float phase = 0.0;
uniform float strength = 1.0;     // 0 = still (building off: construction, destroyed)

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	float len = max(1.0, (dir > 0.0 ? cloth.z - pole_x : pole_x - cloth.x));
	float d = clamp((px.x - pole_x) * dir, 0.0, len);
	float f = d / len;
	float t = TIME * speed * 6.2831853 + phase;
	float w = sin(t - d / wavelength * 6.2831853);
	float dy = floor(amp * f * w * strength + 0.5);
	float dx = floor(0.9 * f * f * (0.5 + 0.5 * sin(t * 1.7 + 1.3)) * strength + 0.5) * dir;
	vec2 src = px - vec2(-dx, dy);
	vec4 c = vec4(0.0);
	if (src.x >= cloth.x && src.x < cloth.z && src.y >= cloth.y && src.y < cloth.w) {
		c = texture(TEXTURE, (src + 0.5) * TEXTURE_PIXEL_SIZE);
	}
	COLOR = c * COLOR;
}
