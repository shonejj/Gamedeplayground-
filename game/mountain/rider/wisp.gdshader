shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Air curling off the tips of the wing.

#include "res://mountain/core/color.gdshaderinc"

void fragment() {
	ALBEDO = as_color(COLOR.rgb);
	ALPHA = COLOR.a;
}
