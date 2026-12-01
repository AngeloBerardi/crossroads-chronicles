shader_type spatial;
render_mode specular_disabled;
// Painterly ground: vertex colours, large soft colour patches, fine grain, and the deployment zone.
uniform vec4 zone = vec4(0.0);          // x0, z0, x1, z1 (world)
uniform float zone_on = 0.0;
uniform vec3 zone_col : source_color = vec3(0.95, 0.78, 0.35);
uniform float patch_scale = 0.045;
varying vec3 wpos;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float n = vnoise(wpos.xz * patch_scale) * 0.6 + vnoise(wpos.xz * patch_scale * 3.1) * 0.4;
	c *= 0.86 + 0.26 * n;
	c = mix(c, c * vec3(1.06, 1.02, 0.86), step(0.62, n) * 0.6);
	float g = h2(floor(wpos.xz * 2.0));
	c *= 0.97 + 0.05 * g;
	if (zone_on > 0.5 && wpos.x > zone.x && wpos.x < zone.z && wpos.z > zone.y && wpos.z < zone.w) {
		float border = step(min(min(wpos.x - zone.x, zone.z - wpos.x), min(wpos.z - zone.y, zone.w - wpos.z)), 1.0);
		c = mix(c, zone_col, 0.10 + border * 0.6);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
