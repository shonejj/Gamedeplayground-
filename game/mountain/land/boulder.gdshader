shader_type spatial;
// Loose rocks, painted with the same stone and snow as the cliffs.

#include "rock.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;

varying vec3 world;
varying vec3 up;
varying float sun;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	sun = textureLod(surface_tex, (MODEL_MATRIX[3].xz + 1024.0) / 2048.0, 1.0).b;
}

void fragment() {
	vec3 n = normalize(up);
	float white;
	vec3 rock = rock_color(world * 1.8, n, -0.05, white);
	ALBEDO = mix(rock, vec3(0.80, 0.835, 0.88), white);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.1) / 1.1, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR * sun / PI;
}
