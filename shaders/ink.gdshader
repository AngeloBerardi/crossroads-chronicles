shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Ink outline for props (inverted hull): grows the mesh along its normals and draws the back faces dark.
uniform float width = 0.06;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

global uniform vec4 curve;      // the round horizon (see air.gdshaderinc)

void vertex() {
	VERTEX += NORMAL * width;
	if (curve.z > 0.0) {
		vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(d, d) * curve.z / max(MODEL_MATRIX[1][1], 0.01);
	}
}

void fragment() {
	ALBEDO = ink;
}
