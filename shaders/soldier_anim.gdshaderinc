// Shared by soldier.gdshader and soldier_ink.gdshader: the walk / blow animation in the vertex stage.
// INSTANCE_CUSTOM: r = phase, g = moving (0..1.6), b = blow (0..1), a = team (0/1) + 2 if selected
vec3 soldier_anim(vec3 v, vec2 uv, vec4 c, float time) {
	float t = time * 9.0 + c.r * 6.2831;
	float mv = c.g;
	if (uv.y > 0.5) {
		float s = v.x > 0.0 ? 1.0 : -1.0;
		if (v.z > 0.35 || v.z < -0.35) { s = v.z > 0.0 ? 1.0 : -1.0; }
		v.z += sin(t) * s * 0.22 * mv * clamp(1.0 - v.y, 0.0, 1.0);
	}
	if (uv.x > 0.5) {
		v.z -= c.b * 0.55;
		v.y += c.b * 0.12;
	}
	v.y += abs(sin(t)) * 0.05 * mv;
	return v;
}
