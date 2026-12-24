// Rock with snow on its ledges, shared by the ground and by loose boulders.
uniform sampler2D rock_tex : filter_linear_mipmap_anisotropic, repeat_enable;

const vec3 ROCK_DARK = vec3(0.030, 0.034, 0.041);
const vec3 ROCK_LIGHT = vec3(0.240, 0.243, 0.250);

// Looks at the texture from three sides, so steep faces do not smear.
vec4 rock_sample(vec3 p, vec3 n, float size, out vec3 bump) {
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 sx = texture(rock_tex, vec2(p.z, -p.y) / size);
	vec4 sy = texture(rock_tex, p.xz / size);
	vec4 sz = texture(rock_tex, vec2(p.x, -p.y) / size);
	vec2 bx = sx.xy * 2.0 - 1.0;
	vec2 by = sy.xy * 2.0 - 1.0;
	vec2 bz = sz.xy * 2.0 - 1.0;
	bump = vec3(0.0, -bx.y, bx.x) * w.x + vec3(by.x, 0.0, by.y) * w.y + vec3(bz.x, -bz.y, 0.0) * w.z;
	return sx * w.x + sy * w.y + sz * w.z;
}

// Returns the colour; n becomes the detailed normal and snow says how much snow lies here.
vec3 rock_color(vec3 p, inout vec3 n, float bias, out float snow) {
	vec3 b1;
	vec3 b2;
	vec4 big = rock_sample(p, n, 41.0, b1);
	vec4 small = rock_sample(p + 7.0, n, 11.0, b2);
	float tone = big.b * 0.50 + small.b * 0.50;
	vec3 color = mix(ROCK_DARK, ROCK_LIGHT, smoothstep(0.05, 0.72, tone));
	color *= mix(vec3(0.94, 0.98, 1.05), vec3(1.05, 1.0, 0.94), smoothstep(0.42, 0.60, big.a));
	vec3 bumpy = normalize(n + b1 * 0.85 + b2 * 0.65);
	float catches = bumpy.y + (big.a - 0.5) * 0.75 + (small.a - 0.5) * 0.55;
	snow = smoothstep(0.50, 0.62, catches + bias);
	n = normalize(mix(bumpy, normalize(n + b1 * 0.25), snow));
	return color;
}
