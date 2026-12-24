// Shared by near and far trees.
#include "light.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform float near_range = 105.0; // trees closer than this are built from branches, others are pictures

const float SNOWY = 0.42; // how bright a spot must be to count as snow

// Snow lets light through, needles hardly: soft shade on the far side.
vec3 tree_light(vec3 normal, vec3 light, vec3 view, float white) {
	float facing = dot(normal, light);
	float wrap = mix(0.18, 0.40, white);
	float lit = clamp((facing + wrap) / (1.0 + wrap), 0.0, 1.0);
	float through = pow(clamp(dot(view, -light), 0.0, 1.0), 3.0) * 0.30 * white;
	return vec3(lit + through);
}

float whiteness(vec3 c) {
	return smoothstep(0.10, 0.45, dot(c, vec3(0.333)));
}

// Fresh snow on the tops of the branches only: dark needles below make a wood stand out.
vec3 dress(vec3 c) {
	float light = dot(c, vec3(0.333));
	vec3 needles = mix(vec3(0.012, 0.028, 0.024), vec3(0.085, 0.135, 0.115), smoothstep(0.02, 0.36, light));
	return mix(needles, c, smoothstep(SNOWY - 0.10, SNOWY + 0.16, light));
}
