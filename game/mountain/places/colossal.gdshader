shader_type spatial;
// The colossal landmarks: rock like the mountain around them, or old blue ice. Clear ice swallows the red
// light first, so the deeper you look into it the bluer it gets; where it is thin or broken it turns white.

#include "res://mountain/land/light.gdshaderinc"
#include "res://mountain/land/rock.gdshaderinc"

uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform float ice = 0.0;
uniform float flow = 0.0; // how strongly it has run down and frozen in long columns

varying vec3 world;
varying vec3 facing;
varying float sun;
varying float shade;
varying vec3 lit; // for the light: what shines through, on ice
varying float shade; // for the light: how open the place is

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float ground = textureLod(surface_tex, world.xz / (2.0 * world_half) + 0.5, 1.0).b;
	// High above the snow there is sun, even where the ground lies in the shade of something small.
	float high = world.y - MODEL_MATRIX[3].y;
	sun = mix(ground, 1.0, smoothstep(10.0, 60.0, high) * 0.8 * (1.0 - flow)) * through_clouds(world.xz);
}

void fragment() {
	vec3 n = normalize(facing);
	float open = UV2.x;
	float sky = UV2.y;
	vec3 color;
	float white;
	if (ice > 0.5) {
		vec3 b1;
		vec3 b2;
		vec3 long_ways = vec3(1.0, mix(0.45, 0.10, flow), 1.0);
		vec4 big = rock_sample(world * long_ways, n, 33.0, b1);
		vec4 small = rock_sample(world * long_ways + 5.0, n, 9.0, b2);
		vec3 bumpy = normalize(n + b1 * 0.55 + b2 * 0.40);
		vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float into = pow(clamp(dot(bumpy, eye), 0.0, 1.0), 1.3);
		vec3 deep = mix(vec3(0.045, 0.300, 0.480), vec3(0.150, 0.480, 0.620), big.b);
		vec3 thin = vec3(0.520, 0.740, 0.820);
		color = mix(thin, deep, into * mix(0.95, 0.55, small.b));
		float veins = smoothstep(0.60, 0.80, small.a * 0.55 + big.a * 0.55);
		color = mix(color, vec3(0.74, 0.86, 0.90), veins * 0.55);
		// Cracks and hollows glow, because the light in there has gone through ice.
		color = mix(vec3(0.020, 0.300, 0.560), color, mix(0.45, 1.0, open));
		white = smoothstep(0.42, 0.62, bumpy.y + (big.a - 0.5) * 0.4) * smoothstep(0.2, 0.7, sky);
		n = normalize(mix(bumpy, n, white));
		EMISSION = as_color(vec3(0.004, 0.060, 0.105) * (1.4 - open) * (1.0 - white));
		ROUGHNESS = mix(0.22 + 0.25 * small.b, 0.9, white);
		SPECULAR = 0.5;
	} else {
		float snow;
		color = rock_color(world, n, -0.02, snow);
		white = snow * smoothstep(0.2, 0.7, sky);
		color *= mix(0.45, 1.08, open);
		ROUGHNESS = 0.88;
		SPECULAR = 0.3;
	}
	lit = vec3(0.10, 0.42, 0.62) * ice * (1.0 - white);
	ALBEDO = as_color(mix(color, SNOW * mix(0.85, 1.0, open), white));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	shade = mix(0.35, 1.0, open);
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
}

void light() {
	float facing_sun = clamp((dot(NORMAL, LIGHT) + 0.04) / 1.04, 0.0, 1.0) * ATTENUATION;
	// Ice lets light through: it is bright on the side away from the sun too, most of all towards it.
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.4 + 0.6, 0.0, 1.0);
	float behind = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0);
	vec3 through = lit * (wrap * 0.45 + behind * 1.6);
	DIFFUSE_LIGHT += sunlight(ALBEDO, (vec3(facing_sun) + through) * LIGHT_COLOR * sun / PI, shade);
}
