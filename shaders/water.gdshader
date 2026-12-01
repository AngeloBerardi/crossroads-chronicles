shader_type spatial;
render_mode specular_schlick_ggx;
// Sea and lakes: slow waves of colour and a lighter rim near the coast (shallow water).
uniform vec3 deep : source_color = vec3(0.12, 0.34, 0.52);
uniform vec3 shallow : source_color = vec3(0.32, 0.62, 0.68);
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
varying vec3 wpos;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.15 + TIME * 0.8) * 0.12 + cos(wpos.z * 0.12 + TIME * 0.6) * 0.12;
}

void fragment() {
	float n = vn(wpos.xz * 0.06 + vec2(TIME * 0.05, TIME * 0.03));
	float n2 = vn(wpos.xz * 0.9 - vec2(TIME * 0.3, 0.0));
	vec3 c = mix(deep, shallow, n * 0.2);
	float glint = step(0.93, n2) * 0.18;
	ALBEDO = c + glint;
	ROUGHNESS = 0.25;
	METALLIC = 0.0;
}
