shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "res://shaders/fauna_move.gdshaderinc"
// The ink outline of a wild beast: the same idle motion as its body, then grown along the normals.
uniform float width = 0.06;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

global uniform vec4 curve;

void vertex() {
	VERTEX = fauna_move(VERTEX, UV, MODEL_MATRIX[3].xyz, TIME) + NORMAL * width;
	if (curve.z > 0.0) {
		vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(d, d) * curve.z / max(MODEL_MATRIX[1][1], 0.01);
	}
}

void fragment() {
	ALBEDO = ink;
}
