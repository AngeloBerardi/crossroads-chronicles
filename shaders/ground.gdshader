shader_type spatial;
render_mode specular_disabled;
#define TOON_JIT
#include "res://shaders/toon.gdshaderinc"
// Battlefield ground in layers: two greens in wide patches, dry meadow, clover, bare earth with
// pebbles, wild flowers, leaf litter under the woods, rock on the steep banks, snow; plus the
// deployment zone. Vertex colour: r = woods, g = height (0..1), b = skirt outside the field.
#include "res://shaders/noise.gdshaderinc"
uniform vec4 zone = vec4(0.0);          // x0, z0, x1, z1 (world)
uniform float zone_on = 0.0;
uniform vec3 zone_col : source_color = vec3(0.95, 0.78, 0.35);
uniform vec3 grass_a : source_color = vec3(0.24, 0.39, 0.13);
uniform vec3 grass_b : source_color = vec3(0.36, 0.47, 0.17);
uniform vec3 dry : source_color = vec3(0.58, 0.54, 0.3);
uniform vec3 earth : source_color = vec3(0.42, 0.33, 0.22);
uniform vec3 rock : source_color = vec3(0.5, 0.48, 0.43);
uniform float dryness = 0.25;
uniform float snow = 0.0;
uniform float detail = 1.0;
uniform float town_z = -100000.0;
uniform vec4 plot_rect[4];               // cultivated plots: centre x, z, half width, half depth
uniform vec4 plot_info[4];               // angle, kind (0 wheat, 1 vines, 2 orchard, 3 ploughed, 4 young), used       // sieges: streets and yards inside the walls (z < town_z)              // 0 on the lightest quality: no flowers or pebbles
varying vec3 wpos;
varying vec3 wnrm;
varying float vdist;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	float near = clamp(1.0 - vdist / 140.0, 0.0, 1.0) * detail;
	// wide patches of two greens and dry meadow
	float macro = fbm3(p * 0.011);
	vec3 c = mix(grass_a, grass_b, smoothstep(0.3, 0.7, macro));
	float meadow = fbm3(p * 0.045 + 7.0);
	c = mix(c, dry, smoothstep(0.55 - dryness * 0.3, 0.85, meadow) * (0.35 + dryness));
	// clover: small darker rounds
	float clover = vnoise(p * 0.6 + 3.1);
	c = mix(c, grass_a * 0.92, smoothstep(0.72, 0.86, clover) * 0.3);
	// grain of the blades, fading with distance (no shimmer far away)
	float grain = vnoise(p * 2.7) * 0.6 + vnoise(p * 6.3 + 9.0) * 0.4;
	c *= 1.0 + (grain - 0.5) * 0.22 * (0.4 + 0.6 * near);
	// bare earth and pebbles
	float bare = fbm3(p * 0.028 + 31.0);
	float earth_k = smoothstep(0.64, 0.7, bare);
	vec3 e = earth * (0.85 + 0.3 * vnoise(p * 1.3));
	if (near > 0.0 && earth_k > 0.0) {
		vec2 peb = cells(p * 2.2);
		e = mix(e, rock * 1.1, step(peb.x, 0.16) * step(0.55, peb.y) * near);
	}
	c = mix(c, e, earth_k);
	c = mix(c, mix(c, e, 0.4), smoothstep(0.58, 0.64, bare) * (1.0 - earth_k));
	// wild flowers
	if (near > 0.0) {
		vec2 fl = cells(p * 1.8 + 5.0);
		float flower = step(fl.x, 0.09) * step(0.9, fl.y) * step(0.45, vnoise(p * 0.08)) * near * (1.0 - earth_k) * (1.0 - COLOR.r);
		vec3 fc = fl.y > 0.975 ? vec3(0.8, 0.22, 0.18) : (fl.y > 0.95 ? vec3(0.92, 0.82, 0.3) : (fl.y > 0.925 ? vec3(0.6, 0.48, 0.8) : vec3(0.92, 0.92, 0.86)));
		c = mix(c, fc, flower * (1.0 - snow));
	}
	// leaf litter and moss under the trees
	vec3 litter = mix(vec3(0.27, 0.24, 0.13), vec3(0.18, 0.27, 0.11), vnoise(p * 0.9));
	c = mix(c, litter, smoothstep(0.2, 0.8, COLOR.r) * 0.8);
	// rock on steep banks, with strata
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float strata = vnoise(vec2(wpos.y * 2.5, p.x * 0.05 + p.y * 0.05));
	vec3 r = rock * (0.8 + 0.35 * strata);
	c = mix(c, r, smoothstep(0.32, 0.5, slope + (fbm3(p * 0.2) - 0.5) * 0.15));
	// snow: lies on the flats, thins on the slopes
	float sn = snow * smoothstep(0.35, 0.15, slope) * (0.75 + 0.25 * vnoise(p * 0.4));
	c = mix(c, vec3(0.9, 0.92, 0.96) * (0.92 + 0.08 * grain), clamp(sn, 0.0, 1.0));
	// cultivated plots
	for (int i = 0; i < 4; i++) {
		if (plot_info[i].z < 0.5) { continue; }
		vec2 d = p - plot_rect[i].xy;
		float a = -plot_info[i].x;
		vec2 l = vec2(cos(a) * d.x - sin(a) * d.y, sin(a) * d.x + cos(a) * d.y);
		vec2 e = plot_rect[i].zw - abs(l);
		if (e.x > 0.0 && e.y > 0.0) {
			float edge = smoothstep(0.0, 1.2, min(e.x, e.y));
			int kd = int(plot_info[i].y + 0.5);
			vec3 soil = vec3(0.42, 0.32, 0.21) * (0.85 + 0.2 * vnoise(p * 0.8));
			vec3 pc;
			if (kd == 0) {
				pc = mix(vec3(0.62, 0.52, 0.26), vec3(0.8, 0.68, 0.36), vnoise(p * 0.3)) * (0.9 + 0.1 * sin(l.y * 6.0));
			} else if (kd == 1) {
				pc = mix(soil, grass_a * 0.9, smoothstep(0.3, 0.45, abs(fract(l.x / 2.4) - 0.5)));
			} else if (kd == 2) {
				pc = mix(grass_b, dry, 0.25) * (0.95 + 0.1 * vnoise(p * 0.5));
			} else if (kd == 3) {
				pc = soil * (0.8 + 0.25 * sin(l.x * 7.0 + vnoise(p * 0.2) * 2.0));
			} else {
				pc = mix(vec3(0.33, 0.47, 0.17), soil, 0.25 + 0.25 * step(0.5, fract(l.x * 1.6)));
			}
			c = mix(c, pc, edge * (1.0 - snow * 0.7));
			c = mix(c, soil * 0.9, (1.0 - edge) * 0.5);
		}
	}
	// inside the walls: packed earth and cobbles
	if (wpos.z < town_z) {
		vec2 cb = cells(p * 1.4);
		vec3 cob = mix(vec3(0.5, 0.46, 0.4), vec3(0.62, 0.58, 0.5), cb.y) * (0.75 + 0.25 * smoothstep(0.1, 0.4, cb.x));
		c = mix(vec3(0.46, 0.4, 0.3) * (0.9 + 0.2 * vnoise(p * 0.5)), cob, smoothstep(0.3, 0.6, vnoise(p * 0.07)));
	}
	// the land beyond the field is a little hazier
	c = mix(c, c * vec3(0.95, 0.98, 1.0), COLOR.b * 0.4);
	if (zone_on > 0.5 && wpos.x > zone.x && wpos.x < zone.z && wpos.z > zone.y && wpos.z < zone.w) {
		float border = step(min(min(wpos.x - zone.x, zone.z - wpos.x), min(wpos.z - zone.y, zone.w - wpos.z)), 1.0);
		c = mix(c, zone_col, 0.10 + border * 0.6);
	}
	// ragged, grassy borders for the painted light and the cast shadows
	toon_jit = ((1.0 - cells(wpos.xz * 2.2).x) * 0.55 + vnoise(wpos.xz * 9.0) * 0.45 - 0.5) * 0.5;
	c = mix(c, toon_vivid(c), toon);
	toon_base = c;
	ALBEDO = mix(c, vec3(1.0), toon);
	ROUGHNESS = 1.0;
}
