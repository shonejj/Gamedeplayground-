// What people wear. Plain colours come from one picture, a second one says which parts take the
// wearer's own colours: red the jacket, green the trousers, blue everything bright.
#include "res://mountain/land/light.gdshaderinc"

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D fold_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_tex : filter_linear, repeat_disable;

vec3 dress(vec2 uv, vec3 jacket, vec3 trousers, vec3 bright, out float shade) {
	vec4 mask = texture(mask_tex, uv);
	shade = mask.a;
	return to_light(texture(color_tex, uv).rgb) + jacket * mask.r + trousers * mask.g + bright * mask.b;
}

float baked_sun(vec3 at) {
	return textureLod(surface_tex, at.xz / (2.0 * world_half) + 0.5, 1.0).b * through_clouds(at.xz);
}

vec3 cloth_light(vec3 albedo, vec3 normal, vec3 light, vec3 view, vec3 sun, float shade) {
	float facing = clamp((dot(normal, light) + 0.12) / 1.12, 0.0, 1.0);
	// Cloth has a soft shine at its edges when the sun is behind it.
	float rim = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 4.0) * clamp(dot(-view, light) + 0.5, 0.0, 1.0);
	return sun_in_haze(albedo, facing * mix(0.6, 1.0, shade) * sun / PI, shade, vec4(0.0)) + sun * rim * 0.05;
}
