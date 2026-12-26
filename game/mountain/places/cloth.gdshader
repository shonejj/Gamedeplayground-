shader_type spatial;
render_mode cull_disabled;
// A flag in the wind, fixed at x = 0. Waves run out along it and grow; between gusts it droops.

#include "res://mountain/core/built.gdshaderinc"
#include "res://mountain/land/wind.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.85, 0.34, 0.25);

varying flat int stuff;

vec3 blown(vec3 p, float t, float gust_here) {
	float x = p.x / 2.67;
	float gust = 0.30 + 0.75 * gust_here;
	float a = t * 7.0 - x * 7.5 - p.y * 0.9;
	float wave = sin(a) * 0.23 + sin(a * 1.73 + p.y * 2.1) * 0.09 + sin(a * 0.41) * 0.20;
	float free = x * (0.35 + 0.65 * x);
	p.z += wave * free * (0.7 + gust * 0.6);
	p.y -= x * x * (1.05 - gust) * 1.1 + free * 0.07 * sin(a * 0.8 + 1.0);
	p.x *= 1.0 - 0.10 * x - 0.16 * (1.0 - gust) * x;
	return p;
}

void vertex() {
	stuff = CLOTH;
	float t = TIME + MODEL_MATRIX[3].x * 0.37;
	float here = gust(MODEL_MATRIX[3].xz);
	vec3 p = blown(VERTEX, t, here);
	vec3 px = blown(VERTEX + vec3(0.05, 0.0, 0.0), t, here) - p;
	vec3 py = blown(VERTEX + vec3(0.0, 0.05, 0.0), t, here) - p;
	NORMAL = normalize(cross(px, py));
	TANGENT = normalize(px);
	BINORMAL = normalize(py);
	VERTEX = p;
}

void fragment() {
	ALBEDO = as_color(to_light(texture(stuff_tex, vec3(UV, float(stuff))).rgb) * to_light(tint));
	NORMAL_MAP = vec3(texture(shape_tex, vec3(UV, float(stuff))).xy, 1.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	vec3 through = ALBEDO * clamp(-side, 0.0, 1.0) * 0.7;
	DIFFUSE_LIGHT += sunlight(ALBEDO, (clamp(side, 0.0, 1.0) + through) * LIGHT_COLOR / PI * mix(0.4, 1.0, ATTENUATION), 1.0);
}
