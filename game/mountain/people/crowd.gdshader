shader_type spatial;
render_mode cull_disabled;
// Everyone else. Their poses are rows of a picture: three texels for each bone.

#include "person.gdshaderinc"

uniform sampler2D pose_tex : filter_nearest, repeat_disable;
uniform sampler2D live_tex : filter_nearest, repeat_disable; // one pose worked out for this moment
uniform float clock = 0.0;
uniform vec3 player = vec3(0.0, -9999.0, 0.0); // the player's head: people look there when it is near

const int NECK = 3;
const int HEAD = 4;
const vec3 HEAD_JOINT = vec3(0.0, 1.5477, -0.04449); // at rest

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
	if (row < 0) {
		vec4 p = texelFetch(live_tex, ivec2(which * 3, 0), 0);
		vec4 q = texelFetch(live_tex, ivec2(which * 3 + 1, 0), 0);
		vec4 r = texelFetch(live_tex, ivec2(which * 3 + 2, 0), 0);
		return mat4(vec4(p.x, q.x, r.x, 0.0), vec4(p.y, q.y, r.y, 0.0), vec4(p.z, q.z, r.z, 0.0), vec4(p.w, q.w, r.w, 1.0));
	}
	vec4 a = texelFetch(pose_tex, ivec2(which * 3, row), 0);
	vec4 b = texelFetch(pose_tex, ivec2(which * 3 + 1, row), 0);
	vec4 c = texelFetch(pose_tex, ivec2(which * 3 + 2, row), 0);
	return mat4(vec4(a.x, b.x, c.x, 0.0), vec4(a.y, b.y, c.y, 0.0), vec4(a.z, b.z, c.z, 0.0), vec4(a.w, b.w, c.w, 1.0));
}

mat4 bone_at(int which, ivec2 rows, float t) {
	return bone(which, rows.x) * (1.0 - t) + bone(which, rows.y) * t;
}

// A head that looks so far to the right and up.
mat3 looking(vec2 way) {
	vec2 a = sin(way);
	vec2 b = cos(way);
	return mat3(vec3(b.x, 0.0, a.x), vec3(0.0, 1.0, 0.0), vec3(-a.x, 0.0, b.x))
			* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, b.y, a.y), vec3(0.0, -a.y, b.y));
}

vec2 way_of(vec3 to) {
	return vec2(atan(to.x, -to.z), asin(clamp(to.y / max(length(to), 0.001), -1.0, 1.0)));
}

// Turns a head or a neck towards the player when that is near enough, and not behind.
mat4 look_there(mat4 m, float share, ivec2 rows, float t, float number, mat4 model) {
	mat4 head = bone_at(HEAD, rows, t);
	vec3 pivot = (head * vec4(HEAD_JOINT, 1.0)).xyz;
	vec3 to = player - (model * vec4(pivot, 1.0)).xyz;
	float away = length(to);
	float cares = max(smoothstep(-0.3, 0.2, sin(clock * 0.5 + number * 2.1)), smoothstep(7.0, 4.5, away));
	cares *= smoothstep(15.0, 10.0, away);
	vec2 goal = way_of(transpose(mat3(model)) * to);
	cares *= smoothstep(2.4, 1.7, abs(goal.x)) * share;
	if (cares <= 0.0) {
		return m;
	}
	goal = clamp(goal, vec2(-1.2, -0.5), vec2(1.2, 0.5));
	vec2 now = way_of(mat3(head) * vec3(0.0, 0.0, -1.0));
	mat3 turn = looking(mix(now, goal, cares)) * transpose(looking(now));
	return mat4(vec4(turn * m[0].xyz, 0.0), vec4(turn * m[1].xyz, 0.0), vec4(turn * m[2].xyz, 0.0), vec4(turn * (m[3].xyz - pivot) + pivot, 1.0));
}

void vertex() {
	// INSTANCE_CUSTOM: this moment's row, the next row, how far in between, and a number for colours.
	// When that number is negative the movement runs by itself: its first row, how many rows, and where
	// it begins; from 2 on, everybody with such a movement keeps the same time. Rows below 0: live_tex.
	vec4 custom = INSTANCE_CUSTOM;
	if (custom.w < 0.0) {
		float number = -1.0 - custom.w;
		float pace = custom.z >= 2.0 ? 0.125 : 0.12 + 0.12 * fract(number * 0.618);
		float at = fract(custom.z + clock * pace) * custom.y;
		custom = vec4(custom.x + floor(at), custom.x + mod(floor(at) + 1.0, custom.y), fract(at), number);
	}
	int both = int(UV2.x + 0.5);
	int one = both % 32;
	int two = both / 32;
	ivec2 rows = ivec2(floor(custom.xy + 0.5));
	float t = custom.z;
	mat4 m = bone_at(one, rows, t);
	mat4 n = bone_at(two, rows, t);
	if (rows.x >= 0 && (one == HEAD || one == NECK)) {
		m = look_there(m, one == HEAD ? 1.0 : 0.5, rows, t, custom.w, MODEL_MATRIX);
	}
	if (rows.x >= 0 && UV2.y < 0.99 && (two == HEAD || two == NECK)) {
		n = look_there(n, two == HEAD ? 1.0 : 0.5, rows, t, custom.w, MODEL_MATRIX);
	}
	m = m * UV2.y + n * (1.0 - UV2.y);
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	// On a slope people are placed leaning with the ground. From the hips up they stand upright.
	vec2 tilt = vec2(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[1].xyz));
	tilt /= dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	VERTEX.y -= dot(tilt, VERTEX.xz) * smoothstep(0.15, 0.85, VERTEX.y);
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
