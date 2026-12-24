shader_type sky;
render_mode use_half_res_pass;
// A clear winter day: deep blue above, pale and hazy towards the horizon, thin high clouds.

#include "res://mountain/core/color.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.17, 0.36, 0.68);
uniform vec3 middle : source_color = vec3(0.45, 0.65, 0.88);
uniform vec3 horizon : source_color = vec3(0.80, 0.88, 0.95);
uniform sampler2D puff : filter_linear_mipmap, repeat_enable;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(to_light(horizon), to_light(middle), smoothstep(0.0, 0.22, up));
	color = mix(color, to_light(zenith), smoothstep(0.12, 0.85, up));
	float near_sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	vec3 warm = vec3(1.0, 0.95, 0.86);
	color += warm * (pow(near_sun, 6.0) * 0.12 + pow(near_sun, 60.0) * 0.30 + pow(near_sun, 900.0) * 3.0);
	if (!AT_CUBEMAP_PASS && EYEDIR.y > 0.02) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12);
		float veil = texture(puff, p * vec2(0.05, 0.11) + vec2(TIME * 0.0004, 0.2)).a;
		float wisps = texture(puff, p * vec2(0.17, 0.34) + vec2(TIME * 0.0007, 0.0)).a;
		float cloud = smoothstep(0.10, 0.9, veil * 0.8 + wisps * 0.45) * smoothstep(0.02, 0.18, EYEDIR.y);
		color = mix(color, vec3(0.98, 0.985, 1.0) + warm * pow(near_sun, 8.0) * 0.4, cloud * 0.75);
	}
	COLOR = as_color(color);
}
