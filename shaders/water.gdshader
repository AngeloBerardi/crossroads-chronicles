shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "res://shaders/air.gdshaderinc"
// Clear painted water: pale turquoise over the sand, deep blue offshore, the sky mirrored at grazing
// angles, rings of white foam breathing on the shore, and sparkles under the sun. Depth comes from a
// height texture of the coast. River mode (river = 1): flowing streaks along UV.x, banks along UV.y.
global uniform vec3 sky_low;
global uniform vec3 sky_top;
uniform vec3 deep : source_color = vec3(0.05, 0.32, 0.55);
uniform vec3 mid : source_color = vec3(0.08, 0.55, 0.68);
uniform vec3 shallow : source_color = vec3(0.45, 0.86, 0.80);
uniform sampler2D hmap : filter_linear, repeat_enable;   // the heights, once round the world
uniform vec2 map_size = vec2(5760.0, 2880.0);
uniform float river = 0.0;
varying float water_dim;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (river < 0.5) {
		VERTEX.y += sin(wp.x * 0.15 + TIME * 0.8) * 0.08 + cos(wp.z * 0.12 + TIME * 0.6) * 0.08;
	} else {
		// the river lies on the ground: drawn a hair toward the eye so the banks do not cut through
		vec3 to_eye = CAMERA_POSITION_WORLD - wp;
		float far_off = length(to_eye);
		wp += to_eye / max(far_off, 0.001) * clamp(0.06 + far_off * 0.002, 0.06, 0.9);
		VERTEX = wp - MODEL_MATRIX[3].xyz;
	}
	AIR_VERTEX(wp);
}

void fragment() {
	vec2 p = air_pos.xz;
	vec3 c;
	float foam = 0.0;
	if (river > 0.5) {
		float flow = texture(noise_tex, vec2(UV.x * 0.012 - TIME * 0.11, UV.y * 0.45)).g;
		float bank = 1.0 - smoothstep(0.0, 0.34, min(UV.y, 1.0 - UV.y));
		c = mix(mid, shallow, 0.25 + bank * 0.65) * (0.9 + flow * 0.22);
		foam = smoothstep(0.7, 0.78, flow) * 0.35 + smoothstep(0.82, 1.0, bank) * 0.7;
	} else {
		// one texel every 8 units, east meeting west
		vec2 uv = (p / 8.0 + 0.5) / vec2(map_size.x / 8.0, map_size.y / 8.0 + 1.0);
		float h = -0.25;
		if (uv.y > 0.0 && uv.y < 1.0) {
			h = texture(hmap, uv).r;
		}
		float depth = clamp(-h / 0.2, 0.0, 1.0);
		c = mix(shallow, mid, smoothstep(0.02, 0.3, depth));
		c = mix(c, deep, smoothstep(0.3, 0.95, depth));
		float swell = texture(noise_tex, p * 0.0042 + vec2(TIME * 0.0035, TIME * 0.002)).r;
		c *= 0.88 + 0.26 * swell;
		// foam: a bright lip on the shore and two rings drifting in
		float wob = texture(noise_tex, p * 0.021 + vec2(TIME * 0.008)).g;
		float off_shore = -h + (wob - 0.5) * 0.016;
		foam = 1.0 - smoothstep(0.004, 0.008, off_shore);
		float ring = fract(off_shore * 34.0 - TIME * 0.22);
		foam = max(foam, step(0.84, ring) * (1.0 - smoothstep(0.012, 0.055, off_shore)) * step(0.45, wob));
		foam *= step(-0.06, h);
		// flat ground that dips under the sea behind the coast line is clear shallows, not one sheet of foam
		foam *= smoothstep(-0.016, -0.007, off_shore);
	}
	// wave crests drawn as short pale strokes
	float w1 = texture(noise_tex, p * vec2(0.021, 0.055) + vec2(TIME * 0.011, TIME * 0.004)).g;
	float w2 = texture(noise_tex, p * vec2(0.027, 0.063) - vec2(TIME * 0.009, TIME * 0.006)).g;
	float crest = smoothstep(0.66, 0.72, w1) * smoothstep(0.5, 0.62, w2);
	c = mix(c, shallow * 1.15, crest * 0.4 * (1.0 - river));
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - air_pos);
	float fres = pow(1.0 - clamp(view_w.y, 0.0, 1.0), 4.0);
	c = mix(c, mix(sky_low, sky_top, 0.35), fres * 0.75);
	// sparkles toward the sun
	vec3 h_dir = normalize(view_w + sun_dir);
	float spk = texture(noise_tex, p * 0.13 + vec2(TIME * 0.05, -TIME * 0.04)).b * texture(noise_tex, p * 0.09 - vec2(TIME * 0.04, TIME * 0.03)).b;
	float glit = smoothstep(0.52, 0.68, spk) * pow(clamp(h_dir.y, 0.0, 1.0), 18.0);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = mix(c, vec3(0.88, 0.93, 0.95), clamp(foam, 0.0, 1.0));
	if (river < 0.5) {
		// the pack ice of the two ends of the world, broken into floes at its edge
		float pole = min(p.y, map_size.y - p.y);
		float floe = texture(noise_tex, p * 0.011).r * 0.7 + texture(noise_tex, p * 0.047).g * 0.3;
		float ice = smoothstep(0.0, 0.08, floe - clamp((pole - 40.0) / 150.0, 0.0, 1.0));
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.92) * (0.9 + 0.16 * floe), ice);
		glit *= 1.0 - ice;
	}
	EMISSION = glow_col * glit * 1.6;
	AIR_FRAGMENT;
}
