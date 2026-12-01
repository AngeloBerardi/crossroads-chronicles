shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Ink outline pass for the soldiers (inverted hull, same animation).
#include "res://shaders/soldier_anim.gdshaderinc"
uniform float width = 0.05;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

void vertex() {
	VERTEX = soldier_anim(VERTEX, UV, INSTANCE_CUSTOM, TIME);
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink;
}
