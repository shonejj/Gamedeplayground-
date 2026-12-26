shader_type sky;
// Deep above, pale and hazy towards the horizon. High wisps and heaps of cloud drift along, and at dusk
// there are stars, a moon where the sun was, and a faint curtain of green light in the north.
//
// It must not use TIME: the engine would work out the blurred reflections of the sky again for every
// picture. The time comes with the sea of clouds instead.

#include "res://mountain/core/color.gdshaderinc"

global uniform vec4 sea;

uniform vec3 zenith : source_color = vec3(0.17, 0.36, 0.68);
uniform vec3 middle : source_color = vec3(0.45, 0.65, 0.88);
uniform vec3 horizon : source_color = vec3(0.80, 0.88, 0.95);
uniform vec3 warm : source_color = vec3(1.0, 0.95, 0.86); // around the sun
uniform vec3 cloud_bright : source_color = vec3(1.0, 0.99, 0.97);
uniform vec3 cloud_dim : source_color = vec3(0.70, 0.78, 0.90);
uniform float heaps = 0.3; // how much of the sky they cover
uniform float night = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float dots(vec2 p, float share) {
	vec2 cell = floor(p);
	vec3 h = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)))) * 43758.5453);
	float r = length(fract(p) - 0.2 - 0.6 * h.xy);
	return step(1.0 - share, h.z) * smoothstep(0.16, 0.0, r) * fract(h.z * 91.0);
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	float near_sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	vec3 color = mix(to_light(horizon), to_light(middle), smoothstep(0.0, 0.24, up));
	color = mix(color, to_light(zenith), smoothstep(0.10, 0.80, up));
	vec3 glow = to_light(warm);
	// The horizon is brightest below the sun.
	float below = max(dot(normalize(EYEDIR.xz), normalize(LIGHT0_DIRECTION.xz)), 0.0);
	color += glow * pow(below, 3.0) * exp(-up * 7.0) * 0.22;
	color += glow * (pow(near_sun, 6.0) * 0.12 + pow(near_sun, 60.0) * 0.30) * (1.0 - 0.7 * night);
	color += glow * pow(near_sun, 900.0) * 3.0 * (1.0 - night);
	// A ring of ice crystals around the sun.
	float ring = acos(min(near_sun, 1.0));
	color += glow * exp(-pow((ring - 0.384) / 0.014, 2.0)) * 0.05 * (1.0 - night);
	if (!AT_CUBEMAP_PASS && EYEDIR.y > 0.0) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.14);
		if (night > 0.0) {
			float dark = night * smoothstep(0.05, 0.35, up);
			color += vec3(0.9, 0.95, 1.0) * dots(p * 26.0 / (1.0 + dot(p, p) * 0.1), 0.35) * dark;
			// The moon, with its seas.
			float moon = smoothstep(0.0290, 0.0275, ring);
			vec3 side = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.0)));
			vec2 q = vec2(dot(EYEDIR, side), EYEDIR.y - LIGHT0_DIRECTION.y) / 0.029;
			float seas = texture(clouds, q * 0.13 + 0.3).r;
			color = mix(color, vec3(0.95, 0.94, 0.88) * mix(0.62, 1.0, seas), moon * night);
			color += vec3(0.55, 0.65, 0.9) * exp(-ring * 9.0) * 0.16 * night;
			float bend = EYEDIR.x * 3.0 + sin(EYEDIR.x * 5.0 + sea.w * 0.05) * 0.5;
			float ray = texture(clouds, vec2(bend * 0.35 + sea.w * 0.002, 0.4)).b;
			float low = 0.20 + 0.10 * sin(bend * 1.7 + sea.w * 0.03);
			float curtain = smoothstep(low - 0.03, low + 0.05, up) * exp(-max(up - low, 0.0) * 5.0) * smoothstep(0.1, -0.5, EYEDIR.z);
			color += mix(vec3(0.05, 0.55, 0.34), vec3(0.28, 0.14, 0.50), clamp((up - low) * 3.0, 0.0, 1.0)) * curtain * (0.3 + ray) * 0.30 * night;
		}
		float fade = smoothstep(0.0, 0.14, EYEDIR.y);
		float wisps = texture(clouds, p * vec2(0.10, 0.16) + vec2(sea.w * 0.0005, 0.2)).b;
		color = mix(color, to_light(cloud_bright), smoothstep(0.45, 1.0, wisps) * fade * 0.42);
		vec2 at = p * 0.34 + sea.w * vec2(0.0011, 0.0006);
		vec4 heap = texture(clouds, at);
		float solid = smoothstep(1.02 - heaps, 1.22 - heaps, heap.r * 0.85 + heap.b * 0.25);
		vec3 lit = mix(to_light(cloud_dim), to_light(cloud_bright), clamp(heap.g * 1.1, 0.0, 1.0));
		lit += glow * pow(near_sun, 8.0) * (1.0 - solid) * 0.6;
		color = mix(color, lit, solid * fade * 0.92);
	}
	COLOR = as_color(color);
}
