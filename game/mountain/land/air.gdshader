shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Everything soft you can see through: puffs of powder and smoke, clouds, mist, shafts of sunlight,
// rings of ice dust and air curling off the wing. One shader for all, because translating each one
// takes a browser long.

#include "res://mountain/core/color.gdshaderinc"
#include "wind.gdshaderinc"

global uniform float world_half; // the playable square runs from -world_half to world_half, in metres

const int PLAIN = 0; // a flat thing with a picture, or a ribbon
const int RING = 1; // a few wisps chasing each other in a circle
const int PUFF = 2; // particles: round enough to have a sunny and a shady side
const int CLOUD = 3; // always faces you, melts into the slopes it touches, fades when you are near
const int SMOKE = 5; // nine puffs for each chimney, rising by themselves
const int GLOW = 6; // the shine around a lamp
const int PLUME = 7; // snow streaming off a crest, a long quad around its own x axis
const int SHAFT = 4; // sunlight made visible: a long quad that turns about its own y axis

global uniform vec4 sea;
global uniform vec4 daylight; // how bright things in the air are, 1 by day
global uniform float evening; // lamps shine further when it gets dark

uniform int kind = 0;
uniform sampler2D puff : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 tint = vec4(1.0);
uniform vec3 to_sun = vec3(0.4, 0.6, 0.3);
uniform vec3 bright : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 dim : source_color = vec3(0.60, 0.71, 0.89);
uniform float softness = 0.55; // metres over which it fades into other things; for clouds: sizes
uniform float stretch = 0.0; // particles drawn out along the wind
uniform vec2 close = vec2(0.6, 3.0); // metres from the camera between which it fades in
uniform float drift = 0.0; // how far clouds wander, in sizes
uniform float shy = 1.0; // from how many sizes away a cloud begins to fade

varying vec4 ink;
varying float sun;
varying float size;
varying float seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	ink = COLOR;
	seed = fract(at.x * 0.137);
	size = length(MODEL_MATRIX[0].xyz);
	if (kind == SMOKE) {
		// Up, and more and more along with the wind, growing and thinning out.
		float age = fract(TIME * 0.055 + float(INSTANCE_ID % 9) / 9.0 + seed);
		at += vec3(0.86, 0.0, 0.5) * age * age * 9.0 + vec3(0.0, 0.2 + 7.0 * age * (1.0 - 0.35 * age), 0.0);
		size = mix(0.45, 2.7, sqrt(age));
		ink.a *= smoothstep(0.0, 0.10, age) * (1.0 - age) * (1.0 - age);
		sun = 1.0;
		float a = float(INSTANCE_ID) * 1.7 + age * 0.9;
		vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
		seen.xy += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
		MODELVIEW_MATRIX = mat4(1.0);
		VERTEX = seen.xyz;
	} else if (kind == GLOW) {
		vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
		seen.xy += VERTEX.xy * size;
		seen.xyz *= 1.0 - 0.5 / max(length(seen.xyz), 1.0); // in front of the lamp itself
		MODELVIEW_MATRIX = mat4(1.0);
		VERTEX = seen.xyz;
	} else if (kind == PUFF) {
		sun = textureLod(surface_tex, at.xz / (2.0 * world_half) + 0.5, 1.0).b;
		float a = INSTANCE_CUSTOM.x;
		vec2 corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (VERTEX.xy * vec2(1.0 + stretch, 1.0));
		vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
		seen.xy += corner * size;
		MODELVIEW_MATRIX = mat4(1.0);
		VERTEX = seen.xyz;
	} else if (kind == CLOUD) {
		float high = length(MODEL_MATRIX[1].xyz);
		at.xz += vec2(sin(TIME * 0.05 + seed * 40.0), cos(TIME * 0.04 + seed * 70.0)) * size * drift;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * high,
				INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
		float away = length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz);
		ink.a *= smoothstep((size * 0.9 + 60.0) * shy, (size * 2.0 + 160.0) * shy, away);
		if (INSTANCE_ID % 2 == 0) {
			UV.x = 1.0 - UV.x;
		}
	} else if (kind == SHAFT) {
		vec3 along = MODEL_MATRIX[1].xyz;
		vec3 there = at - CAMERA_POSITION_WORLD;
		vec3 side = normalize(cross(along, there)) * size;
		vec3 world = at + side * VERTEX.x + along * VERTEX.y;
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = world;
		// Brightest when you look towards the sun, and gone when you stand in it.
		ink.a *= 0.35 + 0.65 * max(dot(normalize(there), to_sun), 0.0);
		ink.a *= smoothstep(size * 0.7, size * 2.5, length(there));
	} else if (kind == PLUME) {
		vec3 along = MODEL_MATRIX[0].xyz;
		vec3 there = at - CAMERA_POSITION_WORLD;
		size = length(along);
		vec3 side = normalize(cross(along, there)) * length(MODEL_MATRIX[1].xyz);
		// It leaves the crest thin and spreads on its way, and sinks a little.
		float t = VERTEX.x * 0.5 + 0.5;
		vec3 world = at + along * VERTEX.x + side * VERTEX.y * mix(0.12, 1.0, sqrt(t)) - vec3(0.0, t * t * size * 0.16, 0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = world;
		float push = gust(at.xz - along.xz);
		ink.a *= smoothstep(0.28, 0.75, push) * smoothstep(20.0, 120.0, length(there));
		// From in front and behind one looks along it.
		ink.a *= 1.0 - 0.7 * pow(abs(dot(normalize(there), along / size)), 4.0);
	}
	// A sea of clouds hides what lies below it. These are drawn after it, so they have to do that themselves.
	if (kind >= CLOUD && kind != PLUME && CAMERA_POSITION_WORLD.y > sea.x) {
		ink.a *= 1.0 - sea.z * smoothstep(0.0, sea.y * 0.7, sea.x - at.y);
	}
}

// How far behind this point the next solid thing is, in metres.
float gap_behind(vec2 screen, mat4 inverse_projection, float z) {
	float depth = textureLod(depth_tex, screen, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen * 2.0 - 1.0, depth);
#endif
	vec4 behind = inverse_projection * vec4(ndc, 1.0);
	return z - behind.z / behind.w;
}

float ring(vec2 q, float r) {
	float a = atan(q.y, q.x) / TAU;
	float glow = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		// Each wisp is wider at its head and thins out behind it.
		float t = fract(a * (i % 2 == 0 ? 1.0 : 2.0) - TIME * (0.16 + 0.05 * k) + seed + k * 0.27);
		float at = 0.80 + 0.045 * k * (k > 1.5 ? -0.8 : 1.0) + 0.030 * sin(a * TAU * 2.0 + k * 2.0 + TIME * 0.7);
		float thick = 0.010 + 0.030 * t;
		glow += exp(-pow((r - at) / thick, 2.0)) * smoothstep(0.0, 0.85, t) * (1.0 - smoothstep(0.95, 1.0, t)) * 0.55;
	}
	float dust = textureLod(puff, vec2(a * 3.0 + TIME * 0.05, r * 1.4 + seed), 1.0).a;
	return glow + exp(-pow((r - 0.80) / 0.09, 2.0)) * dust * 0.16;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec4 picture = texture(puff, UV);
	vec3 light = normalize((VIEW_MATRIX * vec4(to_sun, 0.0)).xyz);
	// Snow and mist in the air glow when the sun stands behind them.
	float behind = pow(max(dot(normalize(VERTEX), light), 0.0), 4.0);
	vec3 color = ink.rgb * to_light(tint.rgb);
	float solid = ink.a * tint.a;
	if (kind == RING) {
		float glow = clamp(ring(q, r), 0.0, 1.0);
		color = mix(vec3(0.80, 0.93, 1.0), vec3(1.0), glow);
		solid *= glow * (1.0 - smoothstep(0.93, 1.0, r));
	} else if (kind == PUFF || kind == SMOKE) {
		vec3 n = normalize(vec3(q.x, -q.y, sqrt(max(0.05, 1.0 - r * r))));
		float facing = dot(n, light) * 0.5 + 0.5;
		float lit = clamp(facing * 1.25 - 0.18 + behind * 0.5, 0.0, 1.0) * mix(0.25, 1.0, sun);
		color *= mix(to_light(dim), to_light(bright), lit);
		solid *= picture.a * smoothstep(close.x, close.y, -VERTEX.z);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		solid *= clamp(gap_behind(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z) / softness, 0.0, 1.0);
#endif
	} else if (kind == GLOW) {
		float fall = max(1.0 - r, 0.0);
		solid *= (fall * fall * fall + 0.35 * exp(-r * r * 60.0)) * min(evening * 0.8, 1.3);
	} else if (kind == CLOUD) {
		color *= mix(to_light(dim), to_light(bright), clamp((picture.r - 0.7) / 0.3 + behind, 0.0, 1.0));
		solid *= picture.a;
		solid *= smoothstep(0.0, size * softness, gap_behind(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z));
	} else if (kind == PLUME) {
		vec2 flow = vec2(UV.x * 1.1 - TIME * 0.16 + seed * 7.0, UV.y * 0.30 + seed);
		float thick = texture(puff, flow).b * 0.6 + texture(puff, flow * vec2(2.3, 1.9) - vec2(TIME * 0.12, 0.0)).b * 0.4;
		float rim = 1.0 - q.y * q.y;
		solid *= smoothstep(0.22, 0.85, thick) * rim * rim * smoothstep(0.0, 0.03, UV.x) * pow(1.0 - UV.x, 1.4);
		color *= mix(to_light(dim), to_light(bright), clamp(0.55 + thick * 0.5 + behind, 0.0, 1.0));
	} else if (kind == SHAFT) {
		float dust = textureLod(puff, vec2(UV.x * 0.8 + seed, UV.y * 0.6 - TIME * 0.006), 2.0).a;
		float across = 1.0 - q.x * q.x;
		solid *= across * across * smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y)) * (0.35 + dust);
		// Against the open sky it would look like a searchlight.
		float gap = gap_behind(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
		solid *= smoothstep(0.0, size, gap) * (1.0 - smoothstep(60.0, 160.0, gap));
	} else {
		solid *= picture.a;
	}
	if (kind != GLOW) {
		color *= daylight.rgb;
	}
	ALBEDO = as_color(color);
	ALPHA = solid;
}
