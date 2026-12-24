shader_type spatial;
render_mode cull_disabled;
// Everyone else. Their poses are rows of a picture: three texels for each bone.

#include "person.gdshaderinc"

uniform sampler2D pose_tex : filter_nearest, repeat_disable;

const vec3 TROUSERS[6] = vec3[](
	vec3(0.024, 0.030, 0.050), vec3(0.055, 0.065, 0.080), vec3(0.020, 0.055, 0.110),
	vec3(0.330, 0.340, 0.350), vec3(0.110, 0.060, 0.035), vec3(0.045, 0.085, 0.060)
);
const vec3 BRIGHT[6] = vec3[](
	vec3(0.75, 0.77, 0.80), vec3(0.62, 0.05, 0.03), vec3(0.03, 0.28, 0.33),
	vec3(0.80, 0.42, 0.03), vec3(0.030, 0.035, 0.045), vec3(0.05, 0.14, 0.50)
);

varying flat vec3 trousers;
varying flat vec3 bright;
varying float sun;
varying float shade;

mat4 bone(int which, int row) {
	vec4 a = texelFetch(pose_tex, ivec2(which * 3, row), 0);
	vec4 b = texelFetch(pose_tex, ivec2(which * 3 + 1, row), 0);
	vec4 c = texelFetch(pose_tex, ivec2(which * 3 + 2, row), 0);
	return mat4(vec4(a.x, b.x, c.x, 0.0), vec4(a.y, b.y, c.y, 0.0), vec4(a.z, b.z, c.z, 0.0), vec4(a.w, b.w, c.w, 1.0));
}

void vertex() {
	// INSTANCE_CUSTOM: this moment's row, the next row, how far in between, and a number for colours.
	// When that number is negative the movement runs by itself: its first row, how many rows, and where
	// it begins.
	vec4 custom = INSTANCE_CUSTOM;
	if (custom.w < 0.0) {
		float number = -1.0 - custom.w;
		float at = fract(custom.z + TIME * (0.12 + 0.12 * fract(number * 0.618))) * custom.y;
		custom = vec4(custom.x + floor(at), custom.x + mod(floor(at) + 1.0, custom.y), fract(at), number);
	}
	int both = int(UV2.x + 0.5);
	int one = both % 32;
	int two = both / 32;
	ivec2 rows = ivec2(custom.xy + 0.5);
	float t = custom.z;
	mat4 m = (bone(one, rows.x) * (1.0 - t) + bone(one, rows.y) * t) * UV2.y;
	m += (bone(two, rows.x) * (1.0 - t) + bone(two, rows.y) * t) * (1.0 - UV2.y);
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
	TANGENT = normalize(mat3(m) * TANGENT);
	BINORMAL = normalize(mat3(m) * BINORMAL);
	int pick = int(custom.w + 0.5);
	trousers = TROUSERS[pick % 6];
	bright = BRIGHT[(pick / 6) % 6];
	sun = baked_sun(MODEL_MATRIX[3].xyz);
}

void fragment() {
	float crease;
	ALBEDO = as_color(dress(UV, COLOR.rgb, trousers, bright, crease));
	shade = crease;
	NORMAL_MAP = texture(fold_tex, UV).xyz;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	AO = shade;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	DIFFUSE_LIGHT += cloth_light(ALBEDO, NORMAL, LIGHT, VIEW, ATTENUATION * LIGHT_COLOR * sun, shade);
}
