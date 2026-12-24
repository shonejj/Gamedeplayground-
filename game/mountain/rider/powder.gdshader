shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// A puff of powder: round enough to have a sunny and a shady side, soft where it meets the ground.

#include "res://mountain/core/color.gdshaderinc"

uniform sampler2D puff : filter_linear_mipmap, repeat_disable;
uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 to_sun = vec3(0.4, 0.6, 0.3);
uniform vec3 bright : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 dim : source_color = vec3(0.60, 0.71, 0.89);
uniform float softness = 0.55; // metres over which it fades into other things
uniform float stretch = 0.0; // drawn out along the wind
uniform vec2 close = vec2(0.6, 3.0); // metres from the camera between which it fades in

varying vec4 ink;
varying float sun;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	sun = textureLod(surface_tex, (at.xz + 1024.0) / 2048.0, 1.0).b;
	float a = INSTANCE_CUSTOM.x;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = VERTEX.xy * vec2(1.0 + stretch, 1.0);
	corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * corner;
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	seen.xy += corner * size;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = seen.xyz;
	ink = COLOR;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = texture(puff, UV).a;
	vec3 n = normalize(vec3(q.x, -q.y, sqrt(max(0.05, 1.0 - dot(q, q)))));
	vec3 light = normalize((VIEW_MATRIX * vec4(to_sun, 0.0)).xyz);
	float facing = dot(n, light) * 0.5 + 0.5;
	// Snow in the air glows when the sun stands behind it.
	float behind = pow(max(dot(normalize(VERTEX), light), 0.0), 4.0);
	float lit = clamp(facing * 1.25 - 0.18 + behind * 0.5, 0.0, 1.0) * mix(0.25, 1.0, sun);
	ALBEDO = as_color(mix(to_light(dim), to_light(bright), lit) * ink.rgb);
	float fade = 1.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	fade = clamp((VERTEX.z - back.z / back.w) / softness, 0.0, 1.0);
#endif
	ALPHA = a * ink.a * fade * smoothstep(close.x, close.y, -VERTEX.z);
}
