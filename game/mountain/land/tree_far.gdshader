shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A whole fir as one picture. It picks the photograph that was taken from nearest to where you are, and
// blends into the next one when that is just as near. Changing at once made the woods flicker.

#include "tree.gdshaderinc"

uniform sampler2D tree_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D far_tex : filter_linear, repeat_disable; // blue: sun and shade beyond the border
uniform sampler2D facing_tex : filter_linear_mipmap, repeat_disable;

const vec2 FRAMES = vec2(8.0, 8.0); // turns across; two trees of four heights each down
const float SPAN = 9.6; // metres shown in the height of one frame
const float TALL[2] = float[](8.6, 7.4);
const float PITCH[4] = float[](0.105, 0.471, 0.838, 1.257);
const float BAND = 0.16; // of the way from one photograph to the next, on both sides of the middle

varying float sun;
varying float tone;
varying vec2 inside; // where in the photograph
varying vec2 other_uv;
varying flat float other; // share of the other photograph, up to a half
varying flat float shown;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	// Look from the camera, or from the sun when drawing shadows.
	vec3 toward = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD - base);
	// The colour says which kind of tree this is. The small kind has no photographs of its own: the second
	// one stands in for it.
	int which = min(int(COLOR.g + 0.5), 1);
	float size = length(MODEL_MATRIX[1].xyz) * (COLOR.g > 1.5 ? 0.81 : 1.0);
	float pitch = asin(clamp(toward.y, 0.0, 1.0));
	float down = clamp((pitch - PITCH[0]) / (PITCH[3] - PITCH[0]) * 3.0, 0.0, 3.0);
	float own = atan(MODEL_MATRIX[0].z, MODEL_MATRIX[0].x);
	float turn = atan(toward.x, toward.z) + own;
	float around = fract(0.5 / FRAMES.x - turn / TAU) * FRAMES.x;
	vec2 frame = vec2(floor(around), floor(down + 0.5));
	vec2 off = vec2(around - frame.x - 0.5, down - frame.y); // -0.5 to 0.5
	vec2 share = 0.5 * smoothstep(vec2(0.5 - BAND), vec2(0.5), abs(off));
	vec2 next = frame;
	if (share.x > share.y) {
		next.x = mod(frame.x + sign(off.x), FRAMES.x);
	} else {
		next.y = clamp(frame.y + sign(off.y), 0.0, 3.0);
	}
	other = max(share.x, share.y);
	// A card facing the viewer.
	vec3 side = normalize(vec3(toward.z, 0.0, -toward.x) + vec3(1e-5, 0.0, 0.0));
	vec3 flat_toward = normalize(vec3(toward.x, 0.0, toward.z) + vec3(0.0, 0.0, 1e-5));
	float tilt = clamp(pitch, PITCH[0], PITCH[3]);
	vec3 ahead = flat_toward * cos(tilt) + vec3(0.0, sin(tilt), 0.0);
	vec3 up = cross(ahead, side);
	vec3 middle = base + vec3(0.0, TALL[which] * 0.5 * size, 0.0);
	vec2 corner = VERTEX.xy; // -0.5 to 0.5
	vec3 at = middle + (side * corner.x * SPAN * (2.0 / 3.0) + up * corner.y * SPAN) * size + ahead * 0.8 * size;
	float away = distance(base, eye);
	shown = beyond(near_range, away, PROJECTION_MATRIX[3][3] > 0.5);
	if (shown <= 0.0) {
		at = base;
	}
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
	VERTEX = (inverse(MODELVIEW_MATRIX) * (VIEW_MATRIX * vec4(at, 1.0))).xyz;
	inside = vec2(corner.x + 0.5, 0.5 - corner.y);
	UV = (frame + inside + vec2(0.0, float(which * 4))) / FRAMES;
	other_uv = (next + inside + vec2(0.0, float(which * 4))) / FRAMES;
	NORMAL = vec3(0.0, 1.0, 0.0);
	bool is_outside = max(abs(base.x), abs(base.z)) > world_half - 4.0;
	sun = is_outside ? textureLod(far_tex, base.xz / (2.0 * far_half) + 0.5, 0.0).b : textureLod(surface_tex, base.xz / (2.0 * world_half) + 0.5, 1.0).b;
	sun *= through_clouds(base.xz);
	tone = 0.86 + 0.28 * COLOR.b;
}

void fragment() {
	// From far away the photograph beside this one shows through at the rim.
	vec2 rim = (0.5 - abs(inside - 0.5)) / fwidth(inside);
	if (min(rim.x, rim.y) < 1.5 || (pattern(FRAGCOORD.xy) >= shown && !IN_SHADOW_PASS)) {
		discard;
	}
	vec4 c = texture(tree_tex, UV);
	vec3 facing = texture(facing_tex, UV).xyz;
	if (other > 0.0) {
		c = mix(c, texture(tree_tex, other_uv), other);
		facing = mix(facing, texture(facing_tex, other_uv).xyz, other);
	}
	c.rgb = to_light(c.rgb);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tree_tex, 0));
	// As bright as the branches they stand in for (measured on the same wood).
	ALBEDO = as_color(c.rgb * tone * vec3(1.7, 1.45, 1.27));
	NORMAL = normalize(facing * 2.0 - 1.0 + vec3(0.0, 0.0, 0.25));
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(whiteness(c.rgb));
}

void light() {
	DIFFUSE_LIGHT += sunlight(ALBEDO, tree_light(NORMAL, LIGHT, VIEW, BACKLIGHT.r) * ATTENUATION * LIGHT_COLOR * sun / PI, 1.0);
}
