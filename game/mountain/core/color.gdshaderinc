// All shaders here count in light: twice the number is twice the light. The web version instead gives
// colours, and wants them back, as a screen shows them. These two translate.
#ifndef COLOR_INCLUDED
#define COLOR_INCLUDED

vec3 to_screen(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 from_screen(vec3 c) {
	return mix(c / 12.92, pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Use on everything marked source_color.
vec3 to_light(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return from_screen(c);
#else
	return c;
#endif
}

// Use on everything that goes into ALBEDO, EMISSION or the sky.
vec3 as_color(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return to_screen(c);
#else
	return c;
#endif
}

#endif
