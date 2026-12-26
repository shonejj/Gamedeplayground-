shader_type spatial;
render_mode cull_back;
// The ground. Heights come from a texture, so a flat grid becomes the mountain on the graphics card.

#include "light.gdshaderinc"
#include "rock.gdshaderinc"

uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D path_tex : filter_nearest, repeat_disable; // metres across and along a run, 16 bits each
uniform sampler2D path_way_tex : filter_nearest, repeat_disable; // direction, kind (run or free line), strength
uniform sampler2D surface_tex : filter_linear_mipmap, repeat_disable; // normal x, normal z, sun, hollows
uniform sampler2D cover_tex : filter_linear_mipmap_anisotropic, repeat_disable; // rock, run, ice, tree shade
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_enable; // normal, hollows, spark
uniform sampler2D ice_tex : filter_linear_mipmap_anisotropic, repeat_enable; // cracks
uniform sampler2D spark_tex : filter_nearest_mipmap, repeat_enable;
uniform sampler2D tracks_tex : filter_linear_mipmap_anisotropic, repeat_enable; // normal, hollows, loose snow
uniform sampler2D lines_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_size = 2048.0;
uniform float cell = 3.2;
uniform float near_shadows = 380.0;

uniform sampler2D trail_map : filter_linear, repeat_enable; // depth, thrown-up snow
uniform vec4 trail_area = vec4(0.0, 0.0, 0.001, 1.0); // middle x and z, half size, metres per pixel

uniform vec4 rink = vec4(0.0, 0.0, -9.0, -9.0); // swept ice: middle x and z, half its size
uniform vec4 hockey = vec4(0.0, 0.0, -9.0, -9.0);
uniform vec4 trail = vec4(0.0, 0.0, 1.0, 1.0); // an ellipse around the lake

varying vec3 world;
varying vec2 path; // metres across, metres along
varying vec3 way; // direction x and z, strength
varying float kind;
varying float even; // 1 where the printed tracks fit, 0 where a bend would squeeze or stretch them
varying float sun;
varying float open_sky; // sun getting through the clouds
varying float shade;
varying float glint;
varying vec3 flat_n;

vec2 path_at(ivec2 spot) {
	vec4 p = round(texelFetch(path_tex, clamp(spot, ivec2(0), textureSize(path_tex, 0) - 1), 0) * 255.0);
	return vec2((p.r * 256.0 + p.g - 32768.0) * 0.01, (p.b * 256.0 + p.a) * 0.1);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	open_sky = through_clouds(world.xz);
	ivec2 spot = clamp(ivec2(round((world.xz + half_size) / cell)), ivec2(0), textureSize(height_tex, 0) - 1);
	world.y = texelFetch(height_tex, spot, 0).r + VERTEX.y;
	VERTEX.y = world.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec4 w = texelFetch(path_way_tex, spot, 0);
	path = path_at(spot);
	float a = w.r * TAU;
	kind = round(w.g * 2.55);
	way = vec3(sin(a), cos(a), w.b);
	even = 0.0;
	if (w.b > 0.02) {
		// How far the track picture moves for a step of one cell to each side.
		vec2 wrong = vec2(0.0);
		for (int i = -1; i < 2; i += 2) {
			wrong = max(wrong, abs(vec2(length(path_at(spot + ivec2(i, 0)) - path), length(path_at(spot + ivec2(0, i)) - path)) / cell - 1.0));
		}
		even = 1.0 - smoothstep(0.15, 0.55, max(wrong.x, wrong.y));
	}
}

// Smoother than plain blending between points 2 m apart, which shows as creases close by.
vec4 smooth_surface(vec2 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return texture(surface_tex, uv);
#else
	vec2 size = vec2(textureSize(surface_tex, 0));
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 w0 = f2 - 0.5 * (f2 * f + f);
	vec2 w1 = 1.5 * f2 * f - 2.5 * f2 + 1.0;
	vec2 w3 = 0.5 * (f2 * f - f2);
	// B-spline weights
	w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	w1 = (4.0 - 6.0 * f2 + 3.0 * f2 * f) / 6.0;
	w3 = f2 * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p + 0.5 - 1.0 + w1 / g0) / size;
	vec2 b = (p + 0.5 + 1.0 + w3 / g1) / size;
	return (textureLod(surface_tex, a, 0.0) * g0.x + textureLod(surface_tex, vec2(b.x, a.y), 0.0) * g1.x) * g0.y
			+ (textureLod(surface_tex, vec2(a.x, b.y), 0.0) * g0.x + textureLod(surface_tex, b, 0.0) * g1.x) * g1.y;
#endif
}

// Metres outside a field with round corners.
float outside(vec2 p, vec4 field, float corner) {
	vec2 q = abs(p - field.xy) - field.zw + corner;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
}

// 1 on a line of this half width, softened to the size of a pixel.
float stripe(float off, float wide, float soft) {
	return 1.0 - smoothstep(wide - soft, wide + soft, abs(off));
}

// What is painted under the ice. rgb: colour, a: how much of it shows.
vec4 painted_lines(vec2 p, float soft) {
	const vec3 RED = vec3(0.66, 0.10, 0.08);
	const vec3 BLUE = vec3(0.08, 0.22, 0.55);
	vec2 a = abs(p - hockey.xy);
	if (a.x < hockey.z && a.y < hockey.w) {
		float goal = length(vec2(a.x - 17.5, a.y));
		float red = max(stripe(a.x, 0.13, soft), stripe(a.x - 17.5, 0.06, soft));
		float blue = max(stripe(a.x - 6.0, 0.13, soft), stripe(length(a) - 3.4, 0.06, soft));
		float crease = (1.0 - smoothstep(2.2 - soft, 2.2 + soft, goal)) * step(a.x, 17.5);
		blue = max(blue, max(crease * 0.45, stripe(goal - 2.2, 0.06, soft) * step(a.x, 17.5)));
		red = max(red, 1.0 - smoothstep(0.25 - soft, 0.25 + soft, length(a)));
		return vec4(mix(BLUE, RED, step(blue, red)), max(red, blue) * 0.85);
	}
	// A snowflake in the middle of the rink.
	p -= rink.xy;
	float r = length(p);
	if (r > 7.0) {
		return vec4(0.0);
	}
	float turn = mod(atan(p.y, p.x) + PI / 6.0, PI / 3.0) - PI / 6.0;
	vec2 arm = r * vec2(cos(turn), abs(sin(turn)));
	float flake = stripe(arm.y, 0.11, soft) * step(arm.x, 5.6);
	flake = max(flake, stripe(arm.y - (arm.x - 2.2) * 1.2, 0.15, soft) * step(2.2, arm.x) * step(arm.x, 3.3));
	flake = max(flake, stripe(arm.y - (arm.x - 3.9) * 1.2, 0.15, soft) * step(3.9, arm.x) * step(arm.x, 4.7));
	flake = max(flake, stripe(r - 6.5, 0.08, soft));
	return vec4(vec3(0.72, 0.86, 0.94), flake * 0.7);
}

void fragment() {
	vec2 uv = (world.xz + half_size) / (2.0 * half_size);
	vec4 cover = texture(cover_tex, uv);
	float away = length(VERTEX);
	vec4 surface = away < 260.0 ? smooth_surface(uv) : texture(surface_tex, uv);
	vec2 tilt = surface.xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(tilt.x, sqrt(max(0.02, 1.0 - dot(tilt, tilt))), tilt.y));
	flat_n = n;
	float close = 1.0 - smoothstep(60.0, 300.0, away);

	// --- Snow ---
	float on_run = step(0.5, kind) * step(kind, 1.5) * way.z;
	float on_line = step(1.5, kind) * way.z;
	vec4 fine = texture(snow_tex, world.xz / 12.0);
	vec4 wide = texture(snow_tex, world.zx / 61.0 + 0.37);
	vec4 broad = texture(snow_tex, world.xz / 290.0 + 0.11);
	vec4 drift = texture(snow_tex, vec2(world.x * 0.8 + world.z * 0.6, world.z * 0.8 - world.x * 0.6) / vec2(24.0, 33.0));
	float distant = smoothstep(45.0, 170.0, away);
	float wild = 1.0 - on_run * 0.90;
	vec2 bump = (fine.xy * 2.0 - 1.0) * 0.95 * wild * mix(0.35, 1.0, close);
	bump += (wide.yx * 2.0 - 1.0) * 1.25 * wild + (broad.xy * 2.0 - 1.0) * 0.95 * (1.0 - on_run * 0.5);
	vec2 drifted = drift.xy * 2.0 - 1.0;
	bump += vec2(drifted.x * 0.8 - drifted.y * 0.6, drifted.x * 0.6 + drifted.y * 0.8) * mix(0.9, 1.5, distant) * wild;
	float dent = mix(0.5, fine.b, wild) * 0.30 + mix(0.5, drift.b, wild) * 0.30 + wide.b * 0.25 + broad.b * 0.15;
	dent = 0.5 + (dent - 0.5) * 1.5;
	float loose = 0.0;
	if (way.z > 0.02) {
		vec4 t = on_run > 0.0 ? texture(tracks_tex, vec2(path.x / 39.0 + 0.5, path.y / 80.0))
				: texture(lines_tex, vec2(path.x / 18.0 + 0.5, path.y / 80.0));
		vec2 slope = t.xy * 2.0 - 1.0;
		vec2 along = normalize(way.xy + 1e-4);
		vec2 across = vec2(-along.y, along.x);
		bump += (across * slope.x + along * slope.y) * way.z * even * mix(0.62, 0.85, on_line);
		dent = mix(dent, t.b, 0.6 * way.z * even);
		loose = t.a * way.z * even;
		if (on_run > 0.0 && distant > 0.0) {
			// Single tracks melt together far away. Broader ones take over, as the eye picks them out.
			vec4 d = texture(tracks_tex, vec2(path.x / 39.0 + 0.5, path.y / 80.0) * 0.42 + 0.17);
			slope = (d.xy * 2.0 - 1.0) * distant * way.z;
			bump += (across * slope.x + along * slope.y) * 0.7;
			dent += (d.b - 0.5) * 0.9 * distant * way.z;
		}
	}

	// Fresh marks, pressed in by everyone skiing or walking close by.
	vec2 off = abs(world.xz - trail_area.xy);
	float covered = 1.0 - smoothstep(trail_area.z * 0.86, trail_area.z * 0.98, max(off.x, off.y));
	float pressed = 0.0;
	if (covered > 0.0) {
		vec2 tuv = world.xz / (2.0 * trail_area.z);
		// Four looks at the corners of a small square: this rounds off the dots of the picture.
		vec2 px = 0.8 / vec2(textureSize(trail_map, 0));
		vec2 a = textureLod(trail_map, tuv + px, 0.0).rg;
		vec2 b = textureLod(trail_map, tuv + px * vec2(-1.0, 1.0), 0.0).rg;
		vec2 c = textureLod(trail_map, tuv - px, 0.0).rg;
		vec2 d = textureLod(trail_map, tuv + px * vec2(1.0, -1.0), 0.0).rg;
		vec2 here = (a + b + c + d) * 0.25;
		float e = here.g - here.r;
		vec4 high = vec4(a.g - a.r, b.g - b.r, c.g - c.r, d.g - d.r);
		vec2 grade = vec2(high.x + high.w - high.y - high.z, high.x + high.y - high.z - high.w) * 0.42 / (3.2 * trail_area.w);
		pressed = clamp(here.r * 3.0, 0.0, 1.0) * covered;
		bump = mix(bump, bump * 0.25, pressed) - grade * covered;
		dent = mix(dent, clamp(0.5 + e * 0.9, 0.0, 1.0), clamp(here.r + here.g, 0.0, 1.0) * covered);
		loose = max(loose, here.g * covered);
	}
	vec3 sn = normalize(n + vec3(bump.x, 0.0, bump.y));
	vec3 snow = SNOW * (0.80 + 0.30 * clamp(dent, 0.0, 1.0));
	snow *= mix(vec3(1.0), vec3(0.965, 0.98, 1.0), on_run * (1.0 - loose));
	// A run shows from far away: a bright ribbon between soft darker edges.
	float across_run = abs(path.x);
	float rim = smoothstep(9.0, 13.0, across_run) * (1.0 - smoothstep(14.0, 19.0, across_run));
	snow *= 1.0 + on_run * even * distant * (0.05 * (1.0 - step(14.0, across_run)) - 0.13 * rim);

	// --- Ice: grey-green and clear, with long white cracks, trapped bubbles and blown snow ---
	vec3 color = snow;
	float icy = 0.0;
	float polish = 0.0;
	if (cover.b > 0.05) {
		vec2 q = world.xz + (broad.xy - 0.5) * 14.0;
		float deep = smoothstep(0.30, 0.70, texture(snow_tex, world.xz / 690.0 + 0.2).b * 0.75 + broad.b * 0.25);
		vec3 ice = mix(vec3(0.100, 0.215, 0.265), vec3(0.330, 0.500, 0.545), deep);
		// Frost and old skate marks lie on top and make it milky.
		float milky = smoothstep(0.25, 0.75, texture(rock_tex, q / 83.0).a * 0.6 + fine.b * 0.4);
		ice = mix(ice, vec3(0.60, 0.72, 0.76), milky * 0.42);
		// People keep two fields and a trail clear.
		float field = min(outside(world.xz, rink, 18.0), outside(world.xz, hockey, 6.0));
		vec2 round_ = (world.xz - trail.xy) / trail.zw;
		float ring = abs(length(round_) - 1.0) * length(round_) / max(length(round_ / trail.zw), 1e-5);
		float swept = 1.0 - smoothstep(-0.5, 0.4, min(field, ring - 2.4 + (wide.b - 0.5) * 1.6));
		float groomed = 1.0 - smoothstep(-0.3, 0.3, field);
		vec3 broken = texture(ice_tex, world.xz / 240.0).rgb; // metres to cracks (1 is 1.6), and how broken a plate is
		float width = clamp(away * 0.0006, 0.0, 0.4);
		float lines = (1.0 - smoothstep(0.01, 0.06 + width, broken.r)) * 0.95;
		lines += (1.0 - smoothstep(0.05, 0.6, broken.r)) * 0.22; // light caught along the break
		lines += (1.0 - smoothstep(0.01, 0.06 + width, broken.b)) * step(0.45, broken.g) * 0.45 * close;
		lines *= 1.0 - groomed * 0.72;
		lines += pressed * 0.45; // edges scratch it white
		ice = mix(ice, vec3(0.80, 0.88, 0.91), clamp(lines, 0.0, 0.92));
		float bubbles = smoothstep(0.80, 0.90, texture(spark_tex, world.xz / 21.0).b) * smoothstep(0.45, 0.65, wide.b) * close;
		ice = mix(ice, vec3(0.78, 0.87, 0.90), bubbles * 0.5);
		if (field < 0.0) {
			vec4 paint = painted_lines(world.xz, 0.02 + away * 0.0007);
			ice = mix(ice, paint.rgb, paint.a);
		}
		// Snow lies in long drifts across it, thicker towards the shore.
		vec2 wind = vec2(world.x * 0.92 + world.z * 0.39, world.z * 0.92 - world.x * 0.39);
		float drifts = texture(snow_tex, wind / vec2(420.0, 150.0) + 0.6).b * 0.55 + texture(snow_tex, wind / vec2(130.0, 52.0)).b * 0.45;
		float shore = 1.0 - smoothstep(0.45, 0.98, cover.b);
		float dusted = smoothstep(0.455, 0.60, drifts + 0.16 * (fine.b - 0.5) + 0.30 * shore);
		dusted *= 1.0 - swept * 0.94;
		icy = smoothstep(0.35, 0.65, cover.b) * (1.0 - dusted * 0.97);
		polish = icy * (1.0 - milky * 0.6) * (1.0 - clamp(lines, 0.0, 1.0));
		color = mix(snow * vec3(0.97, 0.99, 1.0), ice, icy);
	}
	n = normalize(mix(sn, vec3(0.0, 1.0, 0.0), icy));

	// --- Rock ---
	float bared = 0.0;
	if (cover.r > 0.02) {
		vec3 rn = flat_n; // not n: the bumps of the snow would smear the stone
		float white;
		vec3 rock = rock_color(world, rn, (0.5 - cover.r) * 0.9, white);
		bared = smoothstep(0.12, 0.45, cover.r) * (1.0 - white);
		color = mix(color, rock, bared);
		n = normalize(mix(n, rn, smoothstep(0.05, 0.4, cover.r)));
		icy *= 1.0 - bared;
	}
	ALBEDO = as_color(color);
	ROUGHNESS = mix(mix(0.72, 0.88, bared), 0.42, icy) - polish * 0.24;
	SPECULAR = mix(0.35, 0.5, icy);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Shade from far trees is painted in; near trees cast real shadows.
	float painted = smoothstep(near_shadows * 0.72, near_shadows * 0.95, away);
	sun = open_sky * surface.b * (1.0 - cover.a * 0.72 * painted);
	shade = (0.42 + 0.58 * surface.a) * mix(1.0, 0.72 + 0.5 * dent, 0.8);
	AO = min(shade, 1.0);
	AO_LIGHT_AFFECT = 0.0;
	// Thrown back from sunny snow all around.
	EMISSION = as_color(color * vec3(0.10, 0.12, 0.15) * (1.0 - surface.b) * (1.0 - bared));
	glint = 0.0;
	if (away < 150.0) {
		// Every grain faces its own way, and flashes when that happens to be between you and the sun.
		float a = textureLod(spark_tex, world.xz / 34.0, 0.0).a;
		float b = textureLod(spark_tex, world.zx / 34.0 + 0.4, 0.0).a;
		float flash = fract(a * 7.0 + b * 13.0 + dot(normalize(CAMERA_POSITION_WORLD - world), vec3(9.0, 5.0, 7.0)));
		glint = step(0.985, b) * smoothstep(0.80, 1.0, flash) * (1.0 - smoothstep(50.0, 150.0, away));
		glint *= (1.0 - icy) * (1.0 - bared) * (1.0 - pressed * 0.6);
	}
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	// Light enters snow and comes out nearby, so shade begins softly and a little bluer.
	vec3 wrap = clamp((vec3(facing) + vec3(0.06, 0.09, 0.14)) / vec3(1.06, 1.09, 1.14), 0.0, 1.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * sun / PI;
	DIFFUSE_LIGHT += sunlight(ALBEDO, wrap * lit, shade);
	vec3 h = normalize(VIEW + LIGHT);
	float shine = 2.0 / max(ROUGHNESS * ROUGHNESS * ROUGHNESS * ROUGHNESS, 0.0002) - 2.0;
	float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += lit * step(0.0, facing) * clamp(facing, 0.0, 1.0) * fresnel * (shine + 8.0) * 0.125
			* pow(max(dot(NORMAL, h), 0.0), max(shine, 1.0));
	SPECULAR_LIGHT += lit * glint * 2.2 * clamp(facing + 0.2, 0.0, 1.0);
}
