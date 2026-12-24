shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A fir made of branch pictures, for trees near the camera.

#include "tree.gdshaderinc"

uniform sampler2D branch_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D facing_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 focus = vec3(0.0, -9999.0, 0.0);
uniform vec2 range = vec2(0.0, 105.0); // shown between these distances

varying float sun;
varying float height;
varying vec3 up_vs;
varying float quiver;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float away = distance(base, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (away < range.x || away >= range.y) {
		VERTEX = vec3(0.0);
	}
	height = VERTEX.y;
	// The trunk sways slowly, branch tips tremble.
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + base.x * 0.05 + base.z * 0.03);
	float lift = VERTEX.y * VERTEX.y * 0.0012;
	VERTEX.x += sin(TIME * 1.1 + base.x * 0.3) * lift * gust;
	VERTEX.z += cos(TIME * 0.9 + base.z * 0.3) * lift * gust;
	VERTEX.y += sin(TIME * 2.6 + VERTEX.x * 3.0 + VERTEX.z * 2.0 + base.x) * 0.018 * COLOR.r * gust;
	// Someone skied into it: INSTANCE_CUSTOM.w counts down, .xy says from where.
	quiver = INSTANCE_CUSTOM.w;
	VERTEX.xz += INSTANCE_CUSTOM.xy * sin(quiver * 22.0) * quiver * lift * 9.0;
	sun = textureLod(surface_tex, (base.xz + 1024.0) / 2048.0, 1.0).b;
	up_vs = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec3 target = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
	float far = length(target);
	vec3 dir = target / far;
	float along = dot(VERTEX, dir);
	float beside = length(VERTEX - dir * along);
	float open = (1.0 - smoothstep(2.4, 4.6, beside)) * (1.0 - smoothstep(far - 5.5 - beside * 1.5, far - 2.5 - beside * 1.5, along));
	float grid = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (grid < open * 0.88 && !IN_SHADOW_PASS) {
		discard;
	}
	vec4 c = texture(branch_tex, UV);
	c.rgb = to_light(c.rgb);
	vec2 size = vec2(textureSize(branch_tex, 0));
	vec2 dx = dFdx(UV) * size;
	vec2 dy = dFdy(UV) * size;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = c.a * (1.0 + mip * 0.28); // keep far branches from thinning out
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * size;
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
	DIFFUSE_LIGHT += sunlight(ALBEDO, tree_light(NORMAL, LIGHT, VIEW, BACKLIGHT.r) * ATTENUATION * LIGHT_COLOR * sun / PI, 1.0);
}
