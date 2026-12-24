shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

varying float shine;

void vertex() {
	float a = atan(VERTEX.z, VERTEX.x);
	shine = 0.65 + 0.35 * sin(a * 3.0 - TIME * 2.4);
}

void fragment() {
	ALBEDO = mix(vec3(0.62, 0.90, 1.0), vec3(1.0), shine);
	ALPHA = COLOR.a * shine;
}
