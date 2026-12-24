shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Air turning in a ring: a few wisps of ice dust chasing each other.

#include "res://mountain/core/color.gdshaderinc"

uniform sampler2D puff : filter_linear_mipmap, repeat_enable;

varying float seed;

void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 0.137);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU;
	float glow = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		// Each wisp is wider at its head and thins out behind it.
		float t = fract(a * (i % 2 == 0 ? 1.0 : 2.0) - TIME * (0.16 + 0.05 * k) + seed + k * 0.27);
		float at = 0.80 + 0.045 * k * (k > 1.5 ? -0.8 : 1.0) + 0.030 * sin(a * TAU * 2.0 + k * 2.0 + TIME * 0.7);
		float thick = 0.010 + 0.030 * t;
		glow += exp(-pow((r - at) / thick, 2.0)) * smoothstep(0.0, 0.85, t) * (1.0 - smoothstep(0.95, 1.0, t)) * 0.55;
	}
	float dust = texture(puff, vec2(a * 3.0 + TIME * 0.05, r * 1.4 + seed)).a;
	glow += exp(-pow((r - 0.80) / 0.09, 2.0)) * dust * 0.16;
	ALBEDO = as_color(mix(vec3(0.80, 0.93, 1.0), vec3(1.0), clamp(glow, 0.0, 1.0)));
	ALPHA = clamp(glow, 0.0, 1.0) * COLOR.a * (1.0 - smoothstep(0.93, 1.0, r));
}
