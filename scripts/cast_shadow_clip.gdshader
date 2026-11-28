shader_type canvas_item;
// Cast shadow of a building that stands directly on the terrain (no plinth): only the parts of the
// sprite ABOVE the front edges of its isometric footprint may cast, so no shadow shows up in front
// of the walls. `foot` = half extents of the footprint diamond in local px (origin = its center).

uniform vec2 foot = vec2(80.0, 40.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float front = foot.y * (1.0 - min(abs(local_pos.x) / max(foot.x, 1.0), 1.0));
	if (local_pos.y > front) {
		discard;
	}
	COLOR = texture(TEXTURE, UV) * COLOR;
}
