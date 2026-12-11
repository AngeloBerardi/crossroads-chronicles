shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// The colours of the realms laid over the land: flat, see-through, and curving away with it.
global uniform vec4 curve;
uniform float strength = 1.0;

void vertex() {
	if (curve.z > 0.0) {
		vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(d, d) * curve.z;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * strength;
}
