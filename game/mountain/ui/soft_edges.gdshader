shader_type canvas_item;
render_mode unshaded;
// Makes the mountain look like a miniature: sharp around the player, softly blurred towards the top
// and bottom of the picture, with slightly richer colours.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float focus = 0.52; // height of the sharp band on screen, 0 top to 1 bottom
uniform float strength = 1.0;

void fragment() {
	float off = abs(SCREEN_UV.y - focus);
	float soft = smoothstep(0.20, 0.56, off) * strength;
	vec3 color = textureLod(screen, SCREEN_UV, 0.0).rgb;
	if (soft > 0.01) {
		float level = soft * 2.0;
		vec2 reach = SCREEN_PIXEL_SIZE * soft * 6.0;
		vec3 sum = textureLod(screen, SCREEN_UV, level).rgb * 2.0;
		float all = 2.0;
		for (int i = 0; i < 10; i++) {
			float a = float(i) * 2.39996;
			float r = sqrt((float(i) + 0.6) / 10.0);
			sum += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * reach, level * 0.7).rgb;
			all += 1.0;
		}
		color = mix(color, sum / all, smoothstep(0.0, 0.25, soft));
	}
	float grey = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(grey), color, 1.12);
	vec2 corner = SCREEN_UV - 0.5;
	color *= 1.0 - dot(corner, corner) * 0.22;
	COLOR = vec4(color, 1.0);
}
