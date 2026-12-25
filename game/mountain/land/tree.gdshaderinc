// Shared by near and far trees.
#include "light.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform float near_range = 105.0; // trees closer than this are built from branches, others are pictures

const float FADE = 9.0; // metres over which one way to show a tree turns into the next

// Snow lets light through, needles hardly: soft shade on the far side.
vec3 tree_light(vec3 normal, vec3 light, vec3 view, float white) {
	float facing = dot(normal, light);
	float wrap = mix(0.18, 0.40, white);
	float lit = clamp((facing + wrap) / (1.0 + wrap), 0.0, 1.0);
	float through = pow(clamp(dot(view, -light), 0.0, 1.0), 3.0) * 0.30 * white;
	return vec3(lit + through);
}

// 0 just inside this distance, 1 beyond it. The shadow of a tree does not fade, it changes at once.
float beyond(float border, float away, bool is_shadow) {
	float t = smoothstep(border - FADE, border, away);
	return is_shadow ? step(0.5, t) : t;
}

// A fine pattern of 0 to 1. Two things that share a place each take the points the other leaves out.
float pattern(vec2 at) {
	return fract(52.9829189 * fract(dot(floor(at), vec2(0.06711056, 0.00583715))));
}

float whiteness(vec3 c) {
	return smoothstep(0.10, 0.45, dot(c, vec3(0.333)));
}
