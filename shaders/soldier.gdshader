shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Soldiers drawn with MultiMesh. Vertex colour magenta = team colour.
// UV.x = 1 on the weapon arm (thrust), UV.y = 1 on legs (walk swing).
// INSTANCE_CUSTOM: r = phase, g = moving (0..1), b = blow (0..1), a = team (0/1) + 2 if selected
uniform vec3 team0 : source_color = vec3(0.8, 0.62, 0.22);
uniform vec3 team1 : source_color = vec3(0.7, 0.18, 0.16);
varying vec3 col;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float team = mod(c.a, 2.0);
	float sel = step(1.5, c.a);
	vec3 base = COLOR.rgb;
	if (COLOR.r > 0.9 && COLOR.g < 0.1 && COLOR.b > 0.9) {
		base = mix(team0, team1, team);
	}
	col = mix(base, vec3(1.0, 0.95, 0.75), sel * 0.35);
	float t = TIME * 9.0 + c.r * 6.2831;
	float mv = c.g;
	if (UV.y > 0.5) {
		float s = VERTEX.x > 0.0 ? 1.0 : -1.0;
		if (VERTEX.z > 0.35 || VERTEX.z < -0.35) { s = VERTEX.z > 0.0 ? 1.0 : -1.0; }
		VERTEX.z += sin(t) * s * 0.22 * mv * clamp(1.0 - VERTEX.y, 0.0, 1.0);
	}
	if (UV.x > 0.5) {
		VERTEX.z -= c.b * 0.55;
		VERTEX.y += c.b * 0.12;
	}
	VERTEX.y += abs(sin(t)) * 0.05 * mv;
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
