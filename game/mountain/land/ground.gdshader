shader_type spatial;
render_mode cull_back;
// The ground. Heights come from a texture, so a flat grid becomes the mountain on the graphics card.

#include "rock.gdshaderinc"

uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D surface_tex : filter_linear_mipmap, repeat_disable; // normal x, normal z, sun, hollows
uniform sampler2D cover_tex : filter_linear_mipmap_anisotropic, repeat_disable; // rock, run, ice, tree shade
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_size = 1024.0;
uniform float cell = 2.0;
uniform float near_shadows = 170.0;

varying vec3 world;
varying float sun;
varying float glint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ivec2 spot = ivec2(round((world.xz + half_size) / cell));
	world.y = texelFetch(height_tex, clamp(spot, ivec2(0), textureSize(height_tex, 0) - 1), 0).r + VERTEX.y;
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = (world.xz + half_size) / (2.0 * half_size);
	vec4 surface = texture(surface_tex, uv);
	vec4 cover = texture(cover_tex, uv);
	vec2 tilt = surface.xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(tilt.x, sqrt(max(0.02, 1.0 - dot(tilt, tilt))), tilt.y));
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(120.0, 420.0, away);

	// Snow: wind ripples off the runs, groomed lines on them.
	vec4 ripple = texture(snow_tex, world.xz / 23.0);
	vec4 drift = texture(snow_tex, world.zx / 97.0 + 0.3);
	float run = smoothstep(0.3, 0.8, cover.g);
	vec3 sn = n;
	sn.xz += ((ripple.xy * 2.0 - 1.0) * 0.20 * near + (drift.xy * 2.0 - 1.0) * 0.24) * (1.0 - run * 0.85);
	float groom = sin(world.x * 4.4 + world.z * 1.3) * 0.5 + 0.5;
	vec3 snow = vec3(0.80, 0.835, 0.88) * (0.95 + 0.08 * drift.b);
	snow *= mix(1.0, 0.955 + 0.045 * groom, run * (1.0 - smoothstep(50.0, 130.0, away)));
	snow = mix(snow, snow * vec3(0.93, 0.955, 0.985), run * 0.8);

	// Ice: deep blue-green with long pale cracks and wind-blown snow.
	vec3 ice = snow;
	float icy = 0.0;
	if (cover.b > 0.05) {
		vec4 frost = texture(rock_tex, world.xz / 150.0);
		vec4 frost2 = texture(rock_tex, world.zx / 61.0);
		ice = mix(vec3(0.060, 0.190, 0.250), vec3(0.250, 0.430, 0.490), smoothstep(0.35, 0.9, frost.b * 0.6 + drift.b * 0.4));
		ice = mix(ice, vec3(0.62, 0.74, 0.80), clamp((1.0 - smoothstep(0.28, 0.42, frost.b)) * 0.8 + (1.0 - smoothstep(0.26, 0.38, frost2.b)) * 0.45, 0.0, 0.85));
		float dusted = smoothstep(0.50, 0.66, texture(snow_tex, world.xz / 260.0).b + 0.18 * (ripple.b - 0.5));
		icy = smoothstep(0.35, 0.65, cover.b) * (1.0 - dusted * 0.9);
	}

	vec3 color = mix(snow, ice, icy);
	n = normalize(mix(sn, vec3(0.0, 1.0, 0.0), icy));
	float bared = 0.0;
	if (cover.r > 0.02) {
		vec3 rn = n;
		float white;
		vec3 rock = rock_color(world, rn, (0.5 - cover.r) * 0.9, white);
		float bare = smoothstep(0.12, 0.45, cover.r) * (1.0 - white);
		color = mix(color, rock, bare);
		n = normalize(mix(n, rn, smoothstep(0.05, 0.4, cover.r)));
		icy *= 1.0 - bare;
		bared = bare;
	}
	ALBEDO = color;
	ROUGHNESS = mix(0.85, 0.42, icy);
	SPECULAR = mix(0.25, 0.4, icy);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Shade from far trees is painted in; near trees cast real shadows.
	float painted = smoothstep(near_shadows * 0.72, near_shadows * 0.95, away);
	sun = surface.b * (1.0 - cover.a * 0.62 * painted);
	EMISSION = color * vec3(0.16, 0.21, 0.30) * (1.0 - surface.b); // light thrown back from sunny snow
	AO = 0.35 + 0.65 * surface.a;
	AO_LIGHT_AFFECT = 0.12;
	glint = 0.0;
	if (away < 110.0) {
		glint = texture(snow_tex, world.xz / 5.5).a * (1.0 - smoothstep(40.0, 110.0, away)) * (1.0 - icy) * (1.0 - bared);
	}
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = clamp((facing + 0.10) / 1.10, 0.0, 1.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * sun;
	DIFFUSE_LIGHT += wrap * lit / PI;
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += lit * pow(max(dot(NORMAL, h), 0.0), mix(220.0, 14.0, ROUGHNESS)) * mix(0.16, 0.01, ROUGHNESS) * step(0.0, facing);
	SPECULAR_LIGHT += lit * glint * 0.22 * wrap;
}
