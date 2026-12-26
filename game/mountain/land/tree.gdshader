shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A fir made of branch pictures, for trees near the camera.

#include "tree.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D branch_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D facing_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 focus = vec3(0.0, -9999.0, 0.0);
uniform vec4 shaken = vec4(0.0); // which tree (x and z), and how far its top is out just now
uniform vec2 range = vec2(0.0, 105.0); // shown between these distances
uniform float own_shade = 0.0; // 1 when nothing casts shadows: the side away from the sun is dark all the same

varying float sun;
varying float height;
varying flat vec2 fades; // how much of the tree has come and gone, 0 to 1
varying vec3 up_vs;
varying vec3 out_vs; // away from the trunk

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float away = distance(base, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	bool is_shadow = PROJECTION_MATRIX[3][3] > 0.5;
	fades = vec2(range.x > 0.0 ? beyond(range.x, away, is_shadow) : 1.0, beyond(range.y, away, is_shadow));
	if (fades.x <= 0.0 || fades.y >= 1.0) {
		VERTEX = vec3(0.0);
	}
	height = VERTEX.y;
	// The trunk sways slowly, branch tips tremble.
	float push = gust(base.xz);
	float lift = VERTEX.y * VERTEX.y * 0.0012;
	float swing = 0.35 + 1.3 * push;
	VERTEX.x += sin(TIME * 1.1 + base.x * 0.3) * lift * swing;
	VERTEX.z += cos(TIME * 0.9 + base.z * 0.3) * lift * swing;
	VERTEX.y += sin(TIME * 2.6 + VERTEX.x * 3.0 + VERTEX.z * 2.0 + base.x) * 0.018 * COLOR.r * (0.4 + 2.2 * push);
	// It leans away from a gust. The model is turned, so the wind is turned back.
	VERTEX += (vec4(wind.x, 0.0, wind.y, 0.0) * MODEL_MATRIX).xyz * lift * push * 5.0;
	// Someone ran into it: it shakes off its snow.
	if (distance(base.xz, shaken.xy) < 0.3) {
		VERTEX.xz += shaken.zw * lift * 9.0;
	}
	sun = textureLod(surface_tex, base.xz / (2.0 * world_half) + 0.5, 1.0).b * through_clouds(base.xz);
	up_vs = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	out_vs = normalize((MODELVIEW_MATRIX * vec4(VERTEX.x, 0.25 * length(VERTEX.xz) + 0.01, VERTEX.z, 0.0)).xyz);
}

void fragment() {
	vec3 target = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
	float far = length(target);
	vec3 dir = target / far;
	float along = dot(VERTEX, dir);
	float beside = length(VERTEX - dir * along);
	float open = (1.0 - smoothstep(2.8, 4.4, beside)) * (1.0 - smoothstep(far - 5.5 - beside * 1.5, far - 2.5 - beside * 1.5, along));
	float grid = pattern(FRAGCOORD.xy);
	if ((grid < open * 1.1 || grid >= fades.x || grid < fades.y) && !IN_SHADOW_PASS) {
		discard;
	}
	vec4 c = texture(branch_tex, UV);
	c.rgb = to_light(c.rgb);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(branch_tex, 0));
	float white = whiteness(c.rgb);
	float deep = COLOR.r;
	ALBEDO = as_color(c.rgb * mix(0.45, 1.0, deep));
	vec3 bumps = texture(facing_tex, UV).xyz * 2.0 - 1.0;
	vec3 n = normalize(NORMAL * (FRONT_FACING ? 1.0 : 1.0) + up_vs * bumps.z * 0.35);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(bumps.x, 0.0, -bumps.y, 0.0)).xyz * 0.45);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	AO = mix(0.35, 1.0, deep);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = vec3(white);
}

void light() {
	float shade = mix(1.0, smoothstep(-0.25, 0.65, dot(normalize(out_vs), LIGHT)), own_shade);
	DIFFUSE_LIGHT += sunlight(ALBEDO, tree_light(NORMAL, LIGHT, VIEW, BACKLIGHT.r) * ATTENUATION * LIGHT_COLOR * sun * shade / PI, 1.0);
}
