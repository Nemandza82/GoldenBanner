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
	// Only sprite parts above the footprint's centre line cast: anything lower would be projected
	// down/right, i.e. in front of the walls (the meta footprint can be wider than the real walls).
	// The cut-off part is hidden behind the building itself.
	if (local_pos.y > 0.0) {
		discard;
	}
	COLOR = texture(TEXTURE, UV) * COLOR;
}
