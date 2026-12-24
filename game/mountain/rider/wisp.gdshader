shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Air curling off the tips of the wing.

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
