shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// Sea and lakes: depth read from a height texture of the coast (turquoise shallows, deep blue far
// out, surf on the shore), small moving waves that catch the sun. River mode (river = 1): flowing
// streaks along UV.x, banks along UV.y.
#include "res://shaders/noise.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.08, 0.26, 0.42);
uniform vec3 mid : source_color = vec3(0.14, 0.42, 0.55);
global uniform float toon;   // painted look: a thinner line of surf
uniform vec3 shallow : source_color = vec3(0.32, 0.64, 0.66);
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float map_size = 720.0;
uniform float river = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (river < 0.5) {
		VERTEX.y += sin(wpos.x * 0.15 + TIME * 0.8) * 0.1 + cos(wpos.z * 0.12 + TIME * 0.6) * 0.1;
	}
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 c;
	float foam = 0.0;
	if (river > 0.5) {
		float flow = vnoise(vec2(UV.x * 0.25 - TIME * 1.2, UV.y * 4.0));
		float bank = 1.0 - smoothstep(0.0, 0.3, min(UV.y, 1.0 - UV.y));
		c = mix(mid, shallow, 0.35 + bank * 0.5) * (0.92 + flow * 0.16);
		foam = step(0.8, flow) * 0.12;
	} else {
		vec2 uv = p / map_size;
		float h = -0.25;
		if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			h = texture(hmap, uv).r;
		}
		float depth = clamp(-h / 0.22, 0.0, 1.0);
		c = mix(shallow, mid, smoothstep(0.0, 0.25, depth));
		c = mix(c, deep, smoothstep(0.25, 0.9, depth));
		// darker patches where the sea bed drops, lighter over sand
		c *= 0.94 + 0.1 * vnoise(p * 0.03 + TIME * 0.02);
		// surf along the shore, breaking in moving bands
		float shore = 1.0 - smoothstep(0.0, 0.05, -h);
		float band = sin(-h * 140.0 + TIME * 1.6 + vnoise(p * 0.2) * 4.0) * 0.5 + 0.5;
		foam = shore * (0.45 + 0.4 * band) * step(-0.05, h);
	}
	// small waves: a bent normal for glints
	float e = 0.6;
	float n0 = vnoise(p * 0.5 + vec2(TIME * 0.4, TIME * 0.25));
	float nx = vnoise((p + vec2(e, 0.0)) * 0.5 + vec2(TIME * 0.4, TIME * 0.25));
	float nz = vnoise((p + vec2(0.0, e)) * 0.5 + vec2(TIME * 0.4, TIME * 0.25));
	vec3 wn = normalize(vec3((n0 - nx) * 0.6, 1.0, (n0 - nz) * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	foam *= mix(1.0, 0.45, toon);
	ALBEDO = mix(c, vec3(0.93, 0.95, 0.95), clamp(foam, 0.0, 1.0));
	ROUGHNESS = mix(0.18, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
