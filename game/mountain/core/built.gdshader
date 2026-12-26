shader_type spatial;
render_mode cull_disabled;

#include "built.gdshaderinc"

uniform bool on_ground = true; // stand in the shade of the mountain
uniform bool see_through = false; // fade when between the camera and the player
global uniform float evening; // lamps and windows shine brighter when it gets dark
uniform float glow = 0.0; // how brightly warm windows shine
uniform float snowy = 1.0;
uniform vec3 focus = vec3(0.0, -9999.0, 0.0);
uniform vec3 tint : source_color = vec3(0.78, 0.22, 0.15);

varying flat int stuff;
varying flat int is_swept;
varying vec3 paint;
varying vec3 world;
varying vec3 up;
varying float sun;
varying float shade;
varying float shine;

void vertex() {
	int code = stuff_code(COLOR.a);
	stuff = code % 16;
	is_swept = (code / 32) % 2;
	paint = COLOR.rgb;
	if ((code / 16) % 2 == 1) {
		paint = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.rgb : to_light(tint);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	sun = through_clouds(world.xz);
	if (on_ground) {
		sun *= textureLod(surface_tex, world.xz / (2.0 * world_half) + 0.5, 1.0).b;
	}
}

void fragment() {
	if (see_through && !IN_SHADOW_PASS) {
		vec3 target = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
		float far = length(target);
		vec3 dir = target / far;
		float along = dot(VERTEX, dir);
		float beside = length(VERTEX - dir * along);
		float open = (1.0 - smoothstep(3.0, 4.6, beside)) * (1.0 - smoothstep(far - 5.5 - beside * 1.5, far - 2.5 - beside * 1.5, along));
		float grid = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (grid < open * 1.1) {
			discard;
		}
	}
	vec4 c = texture(stuff_tex, vec3(UV, float(stuff)));
	vec3 n = texture(shape_tex, vec3(UV, float(stuff))).xyz;
	c.rgb = to_light(c.rgb) * paint;
	vec3 flat_up = normalize(up);
	// Snow lies wherever it can fall and does not slide off.
	float lump = texture(snow_tex, world.xz * 0.31 + world.y * 0.17).b;
	float lies = smoothstep(0.52, 0.80, flat_up.y + (lump - 0.5) * 0.5) * smoothstep(0.35, 0.75, UV2.y) * snowy;
	lies *= is_swept == 1 ? smoothstep(0.66, 0.80, lump) * 0.55 : 1.0;
	lies = stuff == GLASS || stuff == CLOTH ? lies * 0.35 : lies;
	if (stuff == SNOW_STUFF) {
		lies = 1.0;
	}
	shade = mix(0.16, 1.0, UV2.x) * mix(n.z, 1.0, lies);
	ALBEDO = as_color(mix(c.rgb, SNOW * mix(0.93, 1.0, lump), lies));
	ROUGHNESS = mix(c.a, 0.8, lies);
	SPECULAR = stuff == GLASS ? mix(0.9, 0.3, lies) : 0.4;
	METALLIC = 0.0;
	shine = (1.0 - ROUGHNESS) * (1.0 - lies);
	NORMAL_MAP = mix(vec3(n.xy, 1.0), vec3(0.5, 0.5, 1.0), lies * 0.9);
	NORMAL_MAP_DEPTH = 1.0;
	AO = shade;
	AO_LIGHT_AFFECT = 0.0;
	if (stuff == WINDOW) {
		EMISSION = as_color(c.rgb * glow * evening * (1.0 - lies));
	}
}

void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.06) / 1.06, 0.0, 1.0);
	vec3 sunny = ATTENUATION * LIGHT_COLOR * sun;
	DIFFUSE_LIGHT += sunlight(ALBEDO, facing * sunny / PI, shade);
	float gleam = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(6.0, 220.0, shine * shine));
	SPECULAR_LIGHT += sunny * gleam * shine * shine * facing * 0.55;
}
