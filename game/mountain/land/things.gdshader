shader_type spatial;
render_mode cull_disabled;
// Everything that is not ground: trees, houses, people. Colours are stored in the models.

#include "light.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.85, 0.34, 0.25); // for the parts of a model that may change colour
uniform float sway = 0.0; // trees and cloth
uniform float glow = 0.0; // how brightly warm windows shine
uniform bool on_ground = true; // stand in the shade of the mountain
uniform bool self_shadow = true; // thin cloth would darken itself in stripes
uniform bool see_through = false; // fade when between the camera and the player
uniform vec3 focus = vec3(0.0, -9999.0, 0.0);
uniform sampler2D surface_tex : filter_linear, repeat_disable;

varying vec3 paint;
varying float sun;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 mine = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.rgb : tint;
	paint = mix(mine, COLOR.rgb, step(0.5, COLOR.a));
	if (sway > 0.0) {
		float lift = max(VERTEX.y, 0.0);
		VERTEX.x += sin(TIME * 1.3 + base.x * 0.2 + base.z * 0.13) * lift * lift * 0.0011 * sway;
	}
	sun = on_ground ? textureLod(surface_tex, (base.xz + 1024.0) / 2048.0, 1.0).b : 1.0;
}

void fragment() {
	if (see_through) {
		vec3 target = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
		float far = length(target);
		vec3 dir = target / far;
		float along = dot(VERTEX, dir);
		float beside = length(VERTEX - dir * along);
		float open = (1.0 - smoothstep(2.6, 5.0, beside)) * (1.0 - smoothstep(far - 5.5 - beside * 1.5, far - 2.5 - beside * 1.5, along));
		float grid = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (grid < open * 0.86) {
			discard;
		}
	}
	ALBEDO = paint * 0.86;
	ROUGHNESS = 0.8;
	float warm = step(0.9, paint.r) * step(0.5, paint.g) * step(paint.b, 0.3);
	EMISSION = paint * warm * glow;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += sunlight(ALBEDO, clamp((facing + 0.25) / 1.25, 0.0, 1.0) * (self_shadow ? ATTENUATION : 1.0) * LIGHT_COLOR * sun / PI, 1.0);
}
