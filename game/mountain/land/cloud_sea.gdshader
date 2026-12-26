shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A layer of cloud in the far valleys. It is a flat disc at the height of its top; from under it there
// is nothing to see. Every point looks a few steps into the cloud. Where the ground comes up through
// it, it thins out: the height of the ground is asked from a picture, so no depth of the scene is needed.

#include "res://mountain/core/color.gdshaderinc"

global uniform vec4 sea; // height of its top, how deep, how much of it, time in seconds
global uniform vec4 wind;
global uniform float world_half;
global uniform float far_half;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable; // height, light, wisps
uniform sampler2D near_heights : filter_linear, repeat_disable;
uniform sampler2D far_heights : filter_linear, repeat_disable;
uniform vec3 bright = vec3(0.95);
uniform vec3 dim = vec3(0.55, 0.65, 0.82);
uniform vec3 to_sun = vec3(0.4, 0.6, 0.3);
uniform int steps = 6;

const float WIDE = 15000.0;
const float REPEAT = 2400.0; // metres, as in tools/world/make_sky.py

varying vec3 world;

float ground(vec2 at) {
	if (max(abs(at.x), abs(at.y)) < world_half - 8.0) {
		return textureLod(near_heights, at / (2.0 * world_half) + 0.5, 0.0).r;
	}
	return textureLod(far_heights, at / (2.0 * far_half) + 0.5, 0.0).r;
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	// Points close to the middle stand close together.
	world = vec3(eye.x + VERTEX.x * WIDE, sea.x, eye.z + VERTEX.z * WIDE);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	vec3 way = world - CAMERA_POSITION_WORLD;
	float start = length(way);
	way /= start;
	float seen = sea.z * smoothstep(0.0, 60.0, CAMERA_POSITION_WORLD.y - sea.x);
	if (seen < 0.01 || sea.z < 0.01) {
		discard;
	}
	float longest = min(sea.y / max(abs(way.y), 0.02), 1600.0);
	float stride = longest / float(steps);
	// Neighbouring points begin a little deeper or higher, or the steps would show as lines.
	float t = stride * mix(0.38, 0.62, fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))));
	vec2 drift = wind.xy * sea.w * 3.0;
	float coarse = log2(max(start * 0.0011 / max(abs(way.y), 0.08), 1.0));
	// Broad shallows and swells, so that the pattern does not show where it repeats.
	float swell = textureLod(clouds, (world.xz - drift * 0.6).yx / 11300.0, 1.0).r;
	float open = 1.0;
	float light = 0.0;
	for (int i = 0; i < steps; i++) {
		vec3 p = world + way * t;
		float under = (sea.x - p.y) / sea.y; // 0 at the top, 1 at the bottom
		vec4 heap = textureLod(clouds, (p.xz - drift) / REPEAT, coarse);
		float room = sea.x - 20.0 - ground(p.xz);
		if (room < 0.0) {
			break;
		}
		float top = (1.0 - heap.r) * 0.62 + (1.0 - swell) * 0.30 + (1.0 - sea.z) * 1.1;
		float dense = smoothstep(0.0, 0.16, under - top) * smoothstep(0.0, 130.0, room);
		dense *= smoothstep(30.0, 200.0, start + t);
		// Every place where one plays lies free: the sea begins beyond.
		dense *= smoothstep(world_half, world_half * 1.3, max(abs(p.x), abs(p.z)));
		float part = 1.0 - exp(-dense * stride * 0.030);
		light += open * part * mix(heap.g, 0.35, clamp((under - top) * 0.9, 0.0, 0.5));
		open *= 1.0 - part;
		if (open < 0.03) {
			break;
		}
		t += stride;
	}
	float solid = 1.0 - open;
	light /= max(solid, 0.001);
	float ahead = pow(max(dot(way, to_sun), 0.0), 4.0);
	vec3 color = mix(dim, bright, clamp(light * 1.25, 0.0, 1.0));
	color += bright * ahead * open * 0.4;
	ALBEDO = as_color(color);
	ALPHA = solid * seen * smoothstep(WIDE, WIDE * 0.75, start);
}
