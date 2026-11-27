// CastShadow layer (CanvasGroup): every shadow sprite drew its silhouette into the group buffer;
// here the union is softened (small blur) and tinted ONCE, so overlaps never darken twice.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float opacity = 0.9;
uniform vec3 tint = vec3(0.02, 0.03, 0.05);
// Blur radius in screen pixels.
uniform float soft = 1.6;

float a_at(vec2 uv) {
	return texture(screen_texture, uv).a;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * soft;
	float a = a_at(SCREEN_UV) * 0.25;
	a += (a_at(SCREEN_UV + vec2(px.x, 0.0)) + a_at(SCREEN_UV - vec2(px.x, 0.0))
		+ a_at(SCREEN_UV + vec2(0.0, px.y)) + a_at(SCREEN_UV - vec2(0.0, px.y))) * 0.125;
	a += (a_at(SCREEN_UV + px) + a_at(SCREEN_UV - px)
		+ a_at(SCREEN_UV + vec2(px.x, -px.y)) + a_at(SCREEN_UV + vec2(-px.x, px.y))) * 0.0625;
	COLOR = vec4(tint, clamp(a, 0.0, 1.0) * opacity);
}
