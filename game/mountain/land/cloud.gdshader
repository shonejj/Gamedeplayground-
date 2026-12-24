shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A soft cloud that always faces the camera, melts into the slopes it touches and fades when you are near.

#include "res://mountain/core/color.gdshaderinc"

uniform sampler2D puff : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying float fade;
varying float size;

void vertex() {
	float size_x = length(MODEL_MATRIX[0].xyz);
	float size_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0] * size_x, INV_VIEW_MATRIX[1] * size_y, INV_VIEW_MATRIX[2] * size_x, MODEL_MATRIX[3]);
	float away = length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz);
	size = size_x;
	fade = smoothstep(size_x * 0.9 + 60.0, size_x * 2.0 + 160.0, away) * COLOR.a;
	if (INSTANCE_ID % 2 == 0) {
		UV.x = 1.0 - UV.x;
	}
}

void fragment() {
	vec4 cloud = texture(puff, UV);
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float soft = smoothstep(0.0, size * 0.55, gap);
	ALBEDO = as_color(mix(vec3(0.70, 0.79, 0.90), vec3(1.0), (cloud.r - 0.7) / 0.3));
	ALPHA = cloud.a * fade * soft * 0.62;
}
