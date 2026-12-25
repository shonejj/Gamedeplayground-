shader_type spatial;
render_mode cull_disabled;
// Ropes of a bridge and cables of a lift. UV.x: how far along it.

#include "res://mountain/core/color.gdshaderinc"

const int LINKS = 33;
uniform vec2 bend[33]; // down and sideways
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec3 tint = vec3(0.22, 0.145, 0.085);
uniform float shine = 0.1;
uniform float radius = 0.0; // how thick it is; far away it is drawn at least as wide as one point

const float ONE_POINT = 0.55; // half of it, in points of the screen

void vertex() {
	float k = UV.x * float(LINKS - 1);
	int i = min(int(k), LINKS - 2);
	vec2 b = mix(bend[i], bend[i + 1], k - float(i));
	VERTEX += across * b.y - vec3(0.0, b.x, 0.0);
	if (radius > 0.0) {
		// Thinner than a point, a rope would come and go from picture to picture.
		float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float point = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		VERTEX += NORMAL * max(point * ONE_POINT - radius, 0.0);
	}
}

void fragment() {
	float strand = 0.75 + 0.25 * sin((UV.x * 900.0 + UV.y * 6.0) * 6.2832);
	ALBEDO = as_color(tint * strand);
	ROUGHNESS = 0.95 - shine;
	SPECULAR = shine;
}
