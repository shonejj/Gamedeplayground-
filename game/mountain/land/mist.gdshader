shader_type fog;
// Slowly drifting mist, thickest low down in the middle of its volume.

uniform sampler3D pattern : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.034;

void fog() {
	vec3 p = WORLD_POSITION * vec3(0.0085, 0.017, 0.0085) + vec3(TIME * 0.006, 0.0, TIME * 0.003);
	float swirl = texture(pattern, p).r * 0.68 + texture(pattern, p * 2.7 + 0.3).r * 0.32;
	float body = clamp(-SDF * 1.6, 0.0, 1.0);
	DENSITY = strength * body * smoothstep(0.40, 0.72, swirl + body * 0.16);
	ALBEDO = vec3(0.96, 0.98, 1.0);
}
