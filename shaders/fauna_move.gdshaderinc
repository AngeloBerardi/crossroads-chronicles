// How a wild beast idles (shared by the body and its ink outline): it paces a step to and fro,
// lowers its head to graze now and then, and birds stir their wings.
// UV.y = 1 on the legs, UV.x = 0.5 on neck and head, UV.x = 1 on wings.
vec3 fauna_move(vec3 v, vec2 uv, vec3 root, float t) {
	float phase = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.2831;
	float walk = sin(t * 0.23 + phase);
	v.z += walk * 0.45;
	float moving = abs(cos(t * 0.23 + phase));
	if (uv.y > 0.5) {
		float side = v.x < 0.0 ? 0.0 : 3.14159;
		float fore = v.z < 0.0 ? 0.0 : 3.14159;
		float reach = clamp(1.0 - v.y * 1.6, 0.0, 1.0);
		v.z += sin(t * 3.2 + side + fore + phase) * 0.07 * reach * moving;
	}
	if (uv.x > 0.4 && uv.x < 0.6) {
		float graze = smoothstep(0.35, 0.75, sin(t * 0.31 + phase * 2.0));
		float out_front = clamp(-v.z - 0.25, 0.0, 1.2);
		v.y -= graze * out_front * v.y * 0.75;
	}
	if (uv.x > 0.9) {
		v.y += sin(t * 5.0 + phase) * 0.12 * max(0.0, abs(v.x) - 0.1) * step(0.4, sin(t * 0.4 + phase));
	}
	return v;
}
