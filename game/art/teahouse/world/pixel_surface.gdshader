shader_type spatial;
render_mode unshaded;

uniform vec4 pigment : source_color = vec4(1.0);
uniform sampler2D pattern : source_color, hint_default_white, filter_nearest, repeat_enable;
uniform vec2 repeats = vec2(0.5);
uniform vec2 pattern_offset = vec2(0.0);
varying vec2 surface_uv;
varying float face_light;

void vertex() {
	vec3 metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 local_normal = abs(NORMAL);
	if (local_normal.y > max(local_normal.x, local_normal.z)) {
		surface_uv = metric.xz;
	} else if (local_normal.x > local_normal.z) {
		surface_uv = metric.zy;
	} else {
		surface_uv = metric.xy;
	}
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	face_light = 0.86 + 0.14 * clamp(dot(normal, normalize(vec3(-0.52, 0.72, 0.42))), -0.5, 1.0);
}

void fragment() {
	vec3 color = texture(pattern, surface_uv * repeats + pattern_offset).rgb * pigment.rgb;
	ALBEDO = color * face_light + vec3(0.012, 0.009, 0.026) * (1.0 - face_light);
}
