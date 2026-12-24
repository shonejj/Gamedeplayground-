// Sunlight shared by everything on the mountain.
//
// The web version adds the light of a sun with shadows in a second pass, after the picture is already
// stored in screen colours, which would make it far too bright. sunlight() works out what has to be
// added so the sum is the same as in the other renderers.
#include "res://mountain/core/color.gdshaderinc"

global uniform vec3 air_light; // light from the sky, reaching every place
global uniform float two_passes; // 1 when the sun is added in a second pass

const vec3 SNOW = vec3(0.850, 0.872, 0.908);

// The film curve of the other renderers, which the web version does not have: it lifts dark things and
// keeps detail in bright snow. (Hable, as in Godot, for exposure 0.98 and white 2.)
vec3 film(vec3 c) {
	vec3 x = c * 0.98;
	vec3 y = (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.60) + 0.06) - 0.0333333;
	return y / 0.7290;
}

vec3 sunlight(vec3 albedo, vec3 light, float shade) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 dark = albedo * air_light * shade;
	vec3 goal = max(film(dark + albedo * light), dark);
	if (two_passes > 0.5) {
		goal = from_screen(to_screen(goal) - to_screen(dark));
	} else {
		goal -= dark;
	}
	return goal / max(albedo, vec3(0.004));
#endif
	return light;
}
