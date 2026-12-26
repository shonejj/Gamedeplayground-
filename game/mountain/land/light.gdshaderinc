// Sunlight shared by everything on the mountain.
//
// The web version adds the light of a sun with shadows in a second pass, after the picture is already
// stored in screen colours, which would make it far too bright. sunlight() works out what has to be
// added so the sum is the same as in the other renderers.
#include "res://mountain/core/color.gdshaderinc"

global uniform vec3 air_light; // light from the sky, reaching every place
global uniform float two_passes; // 1 when the sun is added in a second pass
global uniform vec4 high_sun; // colour of the sun on high peaks compared with below, and where they begin
global uniform vec4 sea; // the sea of clouds: height of its top, how deep, how much of it, time in seconds
global uniform vec4 haze; // the same haze the engine draws: colour and density
global uniform vec4 haze_low; // height below which it gets thicker, and how fast
global uniform vec4 daylight; // light on things in the air, 1 by day. w: how dark shadows of clouds are
global uniform float world_half; // the playable square runs from -world_half to world_half, in metres
global uniform float far_half; // and the mountains around it from -far_half to far_half

const vec3 SNOW = vec3(0.850, 0.872, 0.908);

// Shadows of clouds drifting over the mountain: how much of the sun gets through at a place.
float through_clouds(vec2 at) {
	vec2 p = at * 0.0062 - TIME * vec2(0.026, 0.010);
	float a = sin(p.x * 1.7 + 1.9 * sin(p.y * 1.1 + 0.4)) + sin(p.y * 2.3 + 1.6 * sin(p.x * 1.3));
	a += 0.55 * sin(p.x * 3.9 + p.y * 3.1 + 2.0 * sin(p.y * 1.9));
	return 1.0 - daylight.w * smoothstep(0.15, 1.35, a);
}

// The film curve of the other renderers, which the web version does not have: it lifts dark things and
// keeps detail in bright snow. (Hable, as in Godot, for exposure 0.98 and white 2.)
vec3 film(vec3 c) {
	vec3 x = c * 0.98;
	vec3 y = (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.60) + 0.06) - 0.0333333;
	return y / 0.7290;
}

// haze_here: colour of the haze between here and the camera, and how much of it.
vec3 sun_in_haze(vec3 albedo, vec3 light, float shade, vec4 haze_here) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 dark = albedo * air_light * shade;
	vec3 goal = max(film(dark + albedo * light), dark);
	if (two_passes > 0.5) {
		// What is on the screen already is dark with haze over it.
		float clear = max(1.0 - haze_here.a, 0.02);
		vec3 over = haze_here.rgb * haze_here.a;
		goal = from_screen(to_screen(goal * clear + over) - to_screen(dark * clear + over)) / clear;
	} else {
		goal -= dark;
	}
	return goal / max(albedo, vec3(0.004));
#endif
	return light;
}

// The last sun still reaches the peaks when the valley lies in shade, and a sea of clouds takes some
// of it from what lies below. Both need to know where this point is: light() gets that from the picture.
vec3 sun_at(vec3 albedo, vec3 light, float shade, vec4 frag, vec3 view, mat4 unproject, mat4 from_view) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float deep = frag.z * 2.0 - 1.0;
#else
	float deep = frag.z;
#endif
	float away = 1.0 / (max(unproject[2][3] * deep + unproject[3][3], 1e-6) * max(view.z, 0.05));
	float y = from_view[3].y - (from_view[0].y * view.x + from_view[1].y * view.y + from_view[2].y * view.z) * away;
	light *= mix(vec3(1.0), high_sun.rgb, smoothstep(high_sun.w - 350.0, high_sun.w + 350.0, y));
	light *= 1.0 - 0.35 * sea.z * (1.0 - smoothstep(sea.x - sea.y, sea.x, y));
	float much = 1.0 - exp(-away * haze.w);
	much = max(much, 1.0 - exp(min(0.0, (y - haze_low.x) * haze_low.y)));
	return sun_in_haze(albedo, light, shade, vec4(haze.rgb, much));
}

#define sunlight(ALB, LIT, DARK) sun_at(ALB, LIT, DARK, FRAGCOORD, VIEW, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)
