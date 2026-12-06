shader_type spatial;
render_mode unshaded;

uniform sampler2D pattern : source_color, filter_nearest, repeat_enable;
uniform vec4 pigment : source_color = vec4(1.0);
uniform vec2 repeats = vec2(0.25);
uniform int room_light = 0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Lay the shadow edges on the same grid as the painted set pieces.
	vec2 p = floor(world_position.xz * 24.0) / 24.0;
	vec3 base = texture(pattern, world_position.xz * repeats).rgb * pigment.rgb;
	float side = abs(p.x);
	float shade = 0.08 + 0.32 * smoothstep(3.8, 7.5, side);
	float light = 0.0;
	vec3 cool = vec3(0.62, 0.65, 0.81);
	if (room_light == 1) {
		// Slanting window light in the costume room, divided by wooden mullions.
		float pane_z = mod(p.y - (p.x + 7.0) * 0.42 + 2.72, 5.45) - 2.72;
		float glass = (1.0 - smoothstep(1.32, 1.56, abs(pane_z)))
				* smoothstep(0.025, 0.10, abs(pane_z));
		float reach = smoothstep(-6.9, -5.6, p.x) * (1.0 - smoothstep(0.8, 4.9, p.x));
		light = glass * reach;
		shade = 0.76 - 0.66 * light + 0.14 * smoothstep(3.0, 6.0, side);
		cool = vec3(0.54, 0.58, 0.75);
	} else if (room_light == 2) {
		// A canopy runs along the tea side of the riverside pier.
		shade = 0.12 + 0.62 * smoothstep(3.9, 5.0, p.x + p.y * 0.035);
	} else if (room_light == 3) {
		float opening = (1.0 - smoothstep(1.5, 4.9, abs(p.x + 0.75 - p.y * 0.11)));
		shade = 0.78 - 0.48 * opening;
		light = opening * 0.34;
		cool = vec3(0.57, 0.60, 0.75);
	} else if (room_light == 4) {
		// Blue dusk under the drum loft and a cross-pier strip of sky on approach.
		shade = 0.32 + 0.34 * (1.0 - smoothstep(-4.2, -1.9, p.y + p.x * 0.13))
				+ 0.26 * smoothstep(4.5, 7.4, side);
		cool = vec3(0.50, 0.63, 0.83);
	} else if (room_light == 5) {
		// The boards catch warm stage light between the cool seating banks.
		float spill = 1.0 - smoothstep(0.27, 1.1, length((p - vec2(-0.25, -4.7)) / vec2(6.0, 10.4)));
		shade = 0.78 - 0.70 * spill;
		light = spill * 0.83;
		cool = vec3(0.52, 0.57, 0.74);
	}
	shade = floor(clamp(shade, 0.0, 1.0) * 10.0 + 0.5) / 10.0;
	light = floor(clamp(light, 0.0, 1.0) * 8.0 + 0.5) / 8.0;
	ALBEDO = base * mix(vec3(1.0), cool, shade) * mix(vec3(1.0), vec3(1.11, 1.045, 0.96), light);
}
