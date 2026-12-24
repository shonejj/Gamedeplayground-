shader_type spatial;
render_mode cull_disabled;
// The player's clothes.

#include "person.gdshaderinc"

uniform vec3 jacket : source_color = vec3(0.89, 0.29, 0.10);
uniform vec3 trousers : source_color = vec3(0.17, 0.21, 0.30);
uniform vec3 bright : source_color = vec3(0.16, 0.62, 0.60);
uniform float snowy = 0.0;
uniform sampler2D snow_tex : filter_linear_mipmap, repeat_enable;

varying vec3 up;
varying float sun;
varying float shade;

void vertex() {
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	sun = baked_sun(MODEL_MATRIX[3].xyz);
}

void fragment() {
	float crease;
	vec3 c = dress(UV, to_light(jacket), to_light(trousers), to_light(bright), crease);
	shade = crease;
	float crust = texture(snow_tex, UV * 2.6).b;
	float white = smoothstep(0.50, 0.62, crust * 0.7 + snowy * 0.42 + up.y * 0.14 - 0.10) * smoothstep(0.0, 0.2, snowy);
	ALBEDO = as_color(mix(c, SNOW, white));
	NORMAL_MAP = texture(fold_tex, UV).xyz;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	AO = shade;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	DIFFUSE_LIGHT += cloth_light(ALBEDO, NORMAL, LIGHT, VIEW, ATTENUATION * LIGHT_COLOR * sun, shade);
}
