shader_type canvas_item;
render_mode blend_mix, unshaded;
// Paints one piece of a track: a groove with ragged ridges of snow beside it.
// COLOR: depth, thrown-up snow, is it a single print, how much of the width is ridge (0: wipe).

varying vec4 ink;

void vertex() {
	ink = COLOR;
}

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

// Soft lumps, about as wide as the given number of pixels.
float lumps(vec2 p, float size) {
	p /= size;
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(grain(p), grain(p + vec2(1.0, 0.0)), f.x),
			mix(grain(p + vec2(0.0, 1.0)), grain(p + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	if (ink.a < 0.01) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else if (ink.b > 0.5 && ink.b < 0.9) {
		// A boot: an oval dimple, deepest in the middle, with a little snow pushed up around it.
		float r = length(UV - 0.5) * 2.0 + (lumps(FRAGCOORD.xy, 2.0) - 0.5) * 0.16;
		float dimple = 1.0 - smoothstep(0.15, 0.78, r);
		float rim = smoothstep(0.55, 0.80, r) * (1.0 - smoothstep(0.80, 1.0, r));
		COLOR = vec4(ink.r * dimple, ink.g * rim * 0.7, 0.0, 1.0 - smoothstep(0.80, 1.0, r));
	} else {
		vec2 from_side = min(UV, 1.0 - UV);
		float edge = from_side.x;
		if (ink.b > 0.5) {
			// Dents from landing are round.
			edge = clamp(1.0 - length(vec2(0.5) - from_side) * 2.0, 0.0, 1.0) * 0.5;
		}
		float ridge = max((ink.a - 0.02) / 0.96, 0.001);
		float t = edge / ridge; // 0 outside, 1 where the groove begins
		vec2 spot = FRAGCOORD.xy;
		float uneven = lumps(spot, 7.0) * 0.6 + lumps(spot.yx + 31.0, 3.0) * 0.4;
		t += (uneven - 0.5) * 0.7 * smoothstep(0.0, 0.5, t);
		float rough = 0.45 + 1.1 * lumps(spot + 57.0, 4.0) * uneven * 1.6;
		float groove = smoothstep(0.85, 1.35, t);
		float bank = smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(0.75, 1.15, t)) * rough;
		float there = max(smoothstep(0.0, 0.30, t) * 0.92, groove);
		COLOR = vec4(ink.r * groove, ink.g * bank, 0.0, there);
	}
}
