shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Window panes one can look through: clear from the front, and the sky in them from the side. Far away
// they close, because thin frames alone would sparkle.

#include "color.gdshaderinc"

uniform vec3 tint = vec3(0.10, 0.17, 0.22);
uniform vec3 sky = vec3(0.60, 0.74, 0.90);
uniform vec2 closes = vec2(70.0, 240.0); // from here to there they become dark glass

void fragment() {
	float side = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float shine = side * side * side;
	// Glass that looks up shows more of the bright sky.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float high = 0.5 + 0.5 * dot(reflect(-VIEW, normalize(NORMAL)), up);
	float far = smoothstep(closes.x, closes.y, -VERTEX.z);
	ALBEDO = as_color(mix(tint, sky, clamp(shine * 0.8 + high * 0.22, 0.0, 1.0)));
	ALPHA = mix(mix(0.26, 0.78, shine), 0.92, far);
}
