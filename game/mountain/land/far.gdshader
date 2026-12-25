shader_type spatial;
render_mode cull_back;
// The mountains you can see but not reach.

#include "light.gdshaderinc"
#include "rock.gdshaderinc"

uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D far_tex : filter_linear_mipmap, repeat_disable; // normal x, normal z, sun, woods
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_size = 12288.0;
uniform float cell = 32.0;
uniform float hole = 2040.0;

varying vec3 world;
varying float sun;
varying float open_sky; // sun getting through the clouds

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	open_sky = through_clouds(world.xz);
	ivec2 spot = ivec2(round((world.xz + half_size) / cell));
	world.y = texelFetch(height_tex, clamp(spot, ivec2(0), textureSize(height_tex, 0) - 1), 0).r;
	world.y -= 30.0 * (1.0 - smoothstep(hole - 40.0, hole + 6.0, max(abs(world.x), abs(world.z))));
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (max(abs(world.x), abs(world.z)) < hole - 50.0) {
		discard;
	}
	vec4 far = texture(far_tex, (world.xz + half_size) / (2.0 * half_size));
	vec2 tilt = far.xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(tilt.x, sqrt(max(0.02, 1.0 - dot(tilt, tilt))), tilt.y));
	vec4 drift = texture(snow_tex, world.xz / 510.0);
	vec4 drift2 = texture(snow_tex, world.zx / 143.0);
	vec3 sn = n;
	sn.xz += (drift.xy * 2.0 - 1.0) * 0.35 + (drift2.xy * 2.0 - 1.0) * 0.30;
	vec3 color = SNOW * (0.86 + 0.18 * drift.b);
	vec3 bump;
	vec4 big = rock_sample(world, n, 330.0, bump);
	float white = smoothstep(0.62, 0.78, n.y + (big.a - 0.5) * 0.45 + (big.b - 0.5) * 0.25);
	color = mix(mix(ROCK_DARK, ROCK_LIGHT, smoothstep(0.05, 0.75, big.b)), color, white);
	n = normalize(mix(normalize(n + bump * 0.8), normalize(sn), white));
	// Woods: dark specks with white in between, denser in some places.
	vec4 speck = texture(snow_tex, world.xz / 57.0);
	float trees = smoothstep(0.30, 0.62, far.a) * smoothstep(0.30, 0.55, drift2.b * 0.6 + drift.b * 0.4);
	color = mix(color, mix(vec3(0.10, 0.135, 0.150), vec3(0.42, 0.47, 0.52), smoothstep(0.42, 0.66, speck.b)), trees * 0.82);
	ALBEDO = as_color(color);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	sun = open_sky * far.b;
}

void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.06) / 1.06, 0.0, 1.0);
	DIFFUSE_LIGHT += sunlight(ALBEDO, facing * LIGHT_COLOR * sun / PI, 1.0);
}
