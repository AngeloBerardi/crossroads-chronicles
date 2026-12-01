shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Ink outline for props (inverted hull): grows the mesh along its normals and draws the back faces dark.
uniform float width = 0.06;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink;
}
