shader_type spatial;
render_mode cull_disabled;
// Ropes of a bridge. UV.x: how far along it.

#include "res://mountain/core/color.gdshaderinc"

const int LINKS = 33;
uniform vec2 bend[33]; // down and sideways
uniform vec3 across = vec3(1.0, 0.0, 0.0);

void vertex() {
	float k = UV.x * float(LINKS - 1);
	int i = min(int(k), LINKS - 2);
	vec2 b = mix(bend[i], bend[i + 1], k - float(i));
	VERTEX += across * b.y - vec3(0.0, b.x, 0.0);
}

void fragment() {
	float strand = 0.75 + 0.25 * sin((UV.x * 900.0 + UV.y * 6.0) * 6.2832);
	ALBEDO = as_color(vec3(0.22, 0.145, 0.085) * strand);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
