shader_type spatial;
// Loose rocks and cliffs: the same stone and snow as the ground, with shade in the cracks.

#include "light.gdshaderinc"
#include "rock.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;

varying vec3 world;
varying vec3 up;
varying float sun;
varying float shade;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	sun = textureLod(surface_tex, (world.xz + 1024.0) / 2048.0, 1.0).b;
}

void fragment() {
	vec3 n = normalize(up);
	float ledge = n.y;
	float white;
	vec3 rock = rock_color(world * 1.6, n, -0.06, white);
	float open = COLOR.r;
	white = clamp(white * smoothstep(0.15, 0.55, open + 0.2) + smoothstep(0.62, 0.80, ledge) * 0.6, 0.0, 1.0);
	ALBEDO = as_color(mix(rock * mix(0.45, 1.08, open), SNOW * mix(0.88, 1.0, open), white));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	shade = mix(0.30, 1.0, open);
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.86;
	SPECULAR = 0.3;
}

void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.04) / 1.04, 0.0, 1.0);
	DIFFUSE_LIGHT += sunlight(ALBEDO, facing * ATTENUATION * LIGHT_COLOR * sun / PI, shade);
}
