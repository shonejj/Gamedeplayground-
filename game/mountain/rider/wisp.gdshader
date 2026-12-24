shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Air curling off the tips of the wing, and the soft shade under somebody in the air.

#include "res://mountain/core/color.gdshaderinc"

uniform sampler2D puff : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 tint = vec4(1.0);

void fragment() {
	ALBEDO = as_color(COLOR.rgb * to_light(tint.rgb));
	ALPHA = COLOR.a * tint.a * texture(puff, UV).a;
}
