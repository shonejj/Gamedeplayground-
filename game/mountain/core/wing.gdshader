shader_type spatial;
render_mode cull_disabled;
// Paraglider cloth: thin enough for the sun to shine through, shivering a little in the wind.

#include "built.gdshaderinc"

uniform float strain = 0.0; // shivers more when pulled hard

varying flat int stuff;
varying vec3 paint;

void vertex() {
	stuff = stuff_code(COLOR.a) % 16;
	paint = COLOR.rgb;
	float high = smoothstep(4.0, 7.0, VERTEX.y);
	float t = TIME * (5.0 + strain * 6.0) + VERTEX.z * 1.7 + MODEL_MATRIX[3].x * 0.1;
	VERTEX += NORMAL * sin(t + VERTEX.x * 2.3) * (0.012 + 0.035 * strain) * high * smoothstep(-0.6, 1.8, VERTEX.z);
}

void fragment() {
	vec4 c = texture(stuff_tex, vec3(UV, float(stuff)));
	ALBEDO = as_color(to_light(c.rgb) * paint);
	NORMAL_MAP = vec3(texture(shape_tex, vec3(UV, float(stuff))).xy, 1.0);
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	AO = mix(0.5, 1.0, UV2.x);
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	// Light that comes through the cloth takes on its colour once more.
	vec3 through = ALBEDO * clamp(-side, 0.0, 1.0) * 0.75;
	vec3 lit = (vec3(clamp(side, 0.0, 1.0)) + through) * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += sunlight(ALBEDO, lit * mix(0.6, 1.0, ATTENUATION), 1.0);
}
