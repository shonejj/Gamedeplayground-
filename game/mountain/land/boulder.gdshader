shader_type spatial;
// Cliffs and loose rocks. Cliffs have few triangles: a picture taken of the real cliff says which way
// every bit of stone faces, how deep the cracks are and how light the stone is. See make_cliffs.py.

#include "light.gdshaderinc"
#include "rock.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform sampler2D cliffs_tex : filter_linear_mipmap_anisotropic, repeat_disable;

const vec3 EYE_UP = vec3(0.0, 0.81915, -0.57358); // how the camera stood that took the pictures
const vec3 EYE_BACK = vec3(0.0, 0.57358, 0.81915);

varying vec3 world;
varying vec3 up;
varying vec3 right_ws;
varying vec3 up_ws;
varying vec3 back_ws;
varying float sun;
varying float shade;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	up = turn * NORMAL;
	right_ws = turn[0];
	up_ws = turn * EYE_UP;
	back_ws = turn * EYE_BACK;
	sun = textureLod(surface_tex, world.xz / (2.0 * world_half) + 0.5, 1.0).b * through_clouds(world.xz);
}

void fragment() {
	vec3 broad = normalize(up);
	vec4 seen = texture(cliffs_tex, UV);
	vec2 tilt = seen.xy * 2.0 - 1.0;
	vec3 facing = right_ws * tilt.x + up_ws * tilt.y + back_ws * sqrt(max(0.0, 1.0 - dot(tilt, tilt)));
	// The sides of a cliff were seen at too flat an angle: there only the grain of the stone counts.
	float is_cliff = step(0.5, COLOR.g) * smoothstep(0.12, 0.38, dot(broad, normalize(back_ws)));
	vec3 n = normalize(mix(broad, facing, is_cliff));
	float open = mix(COLOR.r * mix(1.0, 0.8, COLOR.g), seen.b, is_cliff);
	float tone = mix(0.5, seen.a, is_cliff);
	vec3 bump;
	vec4 grain = rock_sample(world, n, 9.0, bump);
	vec3 rough = normalize(n + bump * mix(0.8, 0.45, is_cliff));
	vec3 rock = mix(ROCK_DARK, ROCK_LIGHT, smoothstep(0.10, 0.90, tone * 0.62 + grain.b * 0.42));
	rock *= mix(vec3(0.95, 0.98, 1.04), vec3(1.06, 1.0, 0.93), smoothstep(0.42, 0.60, grain.a));
	// Snow lies on every ledge, thick on broad ones, and clings to cracks that open upwards.
	float ledge = broad.y * 0.35 + rough.y * 0.65;
	float white = smoothstep(0.50, 0.66, ledge + (grain.a - 0.5) * 0.35 + (0.5 - tone) * 0.15);
	white *= smoothstep(0.10, 0.45, open);
	vec3 soft = normalize(mix(broad, n, 0.45) + vec3(bump.x, 0.0, bump.z) * 0.10);
	n = normalize(mix(rough, soft, white));
	ALBEDO = as_color(mix(rock * mix(0.40, 1.10, open), SNOW * mix(0.85, 1.0, open), white));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	shade = mix(0.25, 1.0, open);
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.86;
	SPECULAR = 0.3;
}

void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.04) / 1.04, 0.0, 1.0);
	DIFFUSE_LIGHT += sunlight(ALBEDO, facing * ATTENUATION * LIGHT_COLOR * sun / PI, shade);
}
