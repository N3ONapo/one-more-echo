shader_type spatial;
render_mode unshaded;

uniform sampler2D ripples : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D reflections : source_color, filter_nearest, repeat_disable;
varying vec2 water_position;

void vertex() {
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 wave_uv = water_position * vec2(0.16, 0.21);
	float roll = sin(water_position.x * 0.81 + TIME * 0.63);
	wave_uv.y += floor(roll * 1.6) / 64.0;
	vec3 water = texture(ripples, wave_uv).rgb;
	// The colour study covers the stage, the moored boats, and the willows on the west bank.
	vec2 reflected_uv = (water_position + vec2(44.0, 24.0)) / vec2(38.0, 42.0);
	reflected_uv.y += floor(roll * 1.7) / 420.0;
	vec4 reflection = texture(reflections, reflected_uv);
	float in_river = step(0.0, reflected_uv.x) * step(reflected_uv.x, 1.0) *
		step(0.0, reflected_uv.y) * step(reflected_uv.y, 1.0);
	ALBEDO = mix(water, reflection.rgb, reflection.a * in_river);
}
