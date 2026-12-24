// Sunlight shared by everything on the mountain.
//
// The web version adds the light of a sun with shadows in a second pass, after the picture is already
// stored in screen colours, which would make it far too bright. sunlight() works out what has to be
// added so the sum is the same as in the other renderers.
global uniform vec3 air_light; // light from the sky, reaching every place
global uniform float two_passes; // 1 when the sun is added in a second pass

const vec3 SNOW = vec3(0.885, 0.905, 0.935);

vec3 to_screen(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 from_screen(vec3 c) {
	return mix(c / 12.92, pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 sunlight(vec3 albedo, vec3 light, float shade) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (two_passes > 0.5) {
		vec3 dark = albedo * air_light * shade;
		vec3 more = to_screen(min(dark + albedo * light, vec3(1.0))) - to_screen(dark);
		return from_screen(more) / max(albedo, vec3(0.004));
	}
#endif
	return light;
}
