shader_type spatial;
render_mode cull_disabled;
// A flag waving in the wind. The cloth starts at x = 0, at the pole.

uniform vec3 tint : source_color = vec3(0.85, 0.34, 0.25);

void vertex() {
	float out_there = clamp(abs(VERTEX.x) / 3.0, 0.0, 1.3);
	float phase = TIME * 5.0 - VERTEX.x * 1.9 + MODEL_MATRIX[3].x;
	VERTEX.z += sin(phase) * 0.30 * out_there;
	VERTEX.y += sin(phase * 0.7) * 0.10 * out_there - out_there * out_there * 0.12;
	NORMAL = normalize(vec3(-cos(phase) * 0.5 * out_there, 0.0, 1.0));
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	EMISSION = tint * 0.12;
}
