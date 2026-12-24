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
	// Which way the nearest edge of this face lies, from how the distance to it changes on screen.
	float rim = COLOR.g * 4.0;
	vec3 px = dFdx(world);
	vec3 py = dFdy(world);
	vec3 rx = cross(py, n);
	vec3 ry = cross(n, px);
	float det = dot(px, rx);
	vec3 outward = -(rx * dFdx(rim) + ry * dFdy(rim)) * sign(det) / max(abs(det), 1e-7);
	outward /= max(length(outward), 1.0);
	// The size of a pixel here: edges thinner than that are left alone.
	float pixel = length(px) + length(py);
	float worn = texture(rock_tex, world.xz / 6.0 + world.y / 9.0).b - 0.5;
	float round_stone = (1.0 - smoothstep(0.02, 0.30 + worn * 0.35, rim)) * (1.0 - smoothstep(0.2, 0.9, pixel));
	n = normalize(n + outward * round_stone * 0.9);
	float white;
	vec3 rock = rock_color(world * 1.6, n, -0.06, white);
	float open = COLOR.r;
	// Snow lies deep on ledges, rounds off towards the rim and is blown away in places along it.
	float lying = smoothstep(0.55, 0.78, ledge + worn * 0.25);
	float pillow = lying * (1.0 - smoothstep(0.0, 0.95, rim));
	vec3 snow_n = normalize(normalize(up) + outward * pillow * 0.75 + vec3(worn, 0.0, -worn) * 0.25);
	white = clamp(white * smoothstep(0.15, 0.55, open + 0.2) + lying, 0.0, 1.0);
	white *= smoothstep(-0.10, 0.06, rim - 0.16 - worn * 0.75 + (1.0 - lying) * 0.4);
	n = normalize(mix(n, snow_n, white * lying));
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
