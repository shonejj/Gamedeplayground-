shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A soft cloud that always faces the camera and melts away when you fly into it.

uniform sampler2D puff : source_color, filter_linear_mipmap, repeat_disable;

varying float fade;

void vertex() {
	float size_x = length(MODEL_MATRIX[0].xyz);
	float size_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0] * size_x, INV_VIEW_MATRIX[1] * size_y, INV_VIEW_MATRIX[2] * size_x, MODEL_MATRIX[3]);
	float away = length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz);
	fade = smoothstep(size_x * 0.9 + 60.0, size_x * 2.0 + 160.0, away) * COLOR.a;
	if (INSTANCE_ID % 2 == 0) {
		UV.x = 1.0 - UV.x;
	}
}

void fragment() {
	vec4 cloud = texture(puff, UV);
	ALBEDO = cloud.rgb * vec3(0.95, 0.975, 1.0);
	ALPHA = cloud.a * fade * 0.55;
}
