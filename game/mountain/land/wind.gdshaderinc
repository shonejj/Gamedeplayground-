// The wind, the same for everything it moves. wind.gd holds the same lines for sounds and for whatever
// moves without a shader: change both.
#ifndef WIND_INCLUDED
#define WIND_INCLUDED

global uniform vec4 wind; // direction x and z, how far its waves have come, strength

// How hard it blows at a place, 0 to about 1. Gusts are waves that run downwind.
float gust(vec2 at) {
	float along = dot(at, wind.xy);
	float across = dot(at, vec2(-wind.y, wind.x));
	float p = along * 0.012 - wind.z + 1.3 * sin(across * 0.006 + wind.z * 0.13);
	float wave = 0.5 + 0.5 * sin(p + 0.7 * sin(p));
	float lull = 0.5 + 0.5 * sin(p * 0.37 + 1.0);
	return wind.w * (0.25 + 0.75 * wave * wave * (0.4 + 0.6 * lull));
}

#endif
