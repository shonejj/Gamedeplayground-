// What people built: timber, steel, stone, glass and cloth from one sheet of 16 surfaces.
// The models carry which surface (COLOR.a), a colour over it (COLOR.rgb), how open each corner is to
// light (UV2.x) and whether snow can fall there (UV2.y). See tools/world/parts.py.
#include "res://mountain/land/light.gdshaderinc"

uniform sampler2DArray stuff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shape_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_tex : filter_linear, repeat_disable;
uniform sampler2D snow_tex : filter_linear_mipmap, repeat_enable;

const int SNOW_STUFF = 7;
const int GLASS = 8;
const int WINDOW = 11;
const int CLOTH = 12;

int stuff_code(float alpha) {
	return int(alpha * 255.0 / 4.0);
}
