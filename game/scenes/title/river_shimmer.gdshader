shader_type canvas_item;
render_mode unshaded;

// Move occasional single-pixel water highlights sideways, keeping the skyline still
uniform float waterline = 0.66;

void fragment() {
	vec2 uv = UV;
	if (uv.y > waterline) {
		float row = floor(uv.y / TEXTURE_PIXEL_SIZE.y);
		float beat = floor(TIME * 5.0);
		float ribbon = mod(row + floor(beat * 0.5), 13.0);
		if (ribbon < 1.0 || (mod(row, 17.0) < 1.0 && ribbon > 5.0)) {
			float side = sin(row * 0.61 + beat * 0.25);
			uv.x = clamp(uv.x + sign(side) * TEXTURE_PIXEL_SIZE.x, 0.0, 1.0);
		}
	}
	COLOR = texture(TEXTURE, uv);
}
