shader_type spatial;
render_mode cull_back;
// The mountains you can see but not reach.

#include "rock.gdshaderinc"

uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D far_tex : filter_linear_mipmap, repeat_disable; // normal x, normal z, sun, woods
uniform float half_size = 6144.0;
uniform float cell = 24.0;
uniform float hole = 1016.0;

varying vec3 world;
varying float sun;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 spot = ivec2(round((world.xz + half_size) / cell));
	world.y = texelFetch(height_tex, clamp(spot, ivec2(0), textureSize(height_tex, 0) - 1), 0).r;
	world.y -= 30.0 * (1.0 - smoothstep(hole - 30.0, hole + 6.0, max(abs(world.x), abs(world.z))));
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (max(abs(world.x), abs(world.z)) < hole - 40.0) {
		discard;
	}
	vec4 far = texture(far_tex, (world.xz + half_size) / (2.0 * half_size));
	vec2 tilt = far.xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(tilt.x, sqrt(max(0.02, 1.0 - dot(tilt, tilt))), tilt.y));
	vec3 bump;
	vec4 big = rock_sample(world, n, 420.0, bump);
	n = normalize(n + bump * 0.7);
	float white = smoothstep(0.66, 0.80, n.y + (big.a - 0.5) * 0.55 + (big.b - 0.5) * 0.25);
	vec3 color = mix(mix(ROCK_DARK, ROCK_LIGHT, big.b * big.b * 1.2), vec3(0.80, 0.835, 0.88), white);
	vec4 clump = texture(rock_tex, world.xz / 170.0);
	float trees = smoothstep(0.42, 0.62, far.a * 0.75 + (clump.b - 0.5) * 0.8);
	color = mix(color, vec3(0.075, 0.115, 0.125), trees * 0.80);
	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	sun = far.b;
}

void light() {
	DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.1) / 1.1, 0.0, 1.0) * LIGHT_COLOR * sun / PI;
}
