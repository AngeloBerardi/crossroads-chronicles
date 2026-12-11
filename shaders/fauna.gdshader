shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/fauna_move.gdshaderinc"
// Wild herds (scripts/battle/fauna.gd), painted with vertex colours and never quite still.
varying vec3 col;

void vertex() {
	col = COLOR.rgb;
	VERTEX = fauna_move(VERTEX, UV, MODEL_MATRIX[3].xyz, TIME);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	AIR_VERTEX(wp);
}

void fragment() {
	ALBEDO = col;
	AIR_FRAGMENT;
}
