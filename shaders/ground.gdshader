shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.3
#define AIR_SOFT 0.16
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/meadow.gdshaderinc"
// Battlefield ground, painted in broad soft strokes: the meadow colours shared with the grass blades,
// warm bare earth, a mossy forest floor, layered cliffs on the steep banks, snow, cultivated plots,
// town streets and the deployment zone. Vertex colour: r = woods, g = height (0..1), b = outside field.
uniform vec4 zone = vec4(0.0);          // x0, z0, x1, z1 (world)
uniform float zone_on = 0.0;
uniform vec3 zone_col : source_color = vec3(1.0, 0.84, 0.36);
uniform vec3 earth : source_color = vec3(0.62, 0.50, 0.34);
uniform vec3 rock : source_color = vec3(0.70, 0.65, 0.55);
uniform float detail = 1.0;
uniform float town_z = -100000.0;       // sieges: streets and yards inside the walls
uniform float town_dir = 1.0;           // 1: the town is at z < town_z, -1: beyond it
uniform vec4 plot_rect[4];              // cultivated plots: centre x, z, half width, half depth
uniform vec4 plot_info[4];              // angle, kind (0 wheat, 1 vines, 2 orchard, 3 ploughed, 4 young), used
varying vec3 wnrm;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR_VERTEX(wp);
}

void fragment() {
	vec3 wpos = air_pos;
	vec2 p = wpos.xz;
	vec4 fine = texture(noise_tex, p * 0.031);
	vec4 mid = texture(noise_tex, p * 0.0093 + vec2(0.2, 0.6));
	vec3 c = meadow_col(p);
	// brush strokes of lighter and darker grass
	float stroke = texture(noise_tex, vec2(p.x * 0.045 + p.y * 0.012, p.y * 0.11)).g;
	c *= 0.9 + 0.2 * stroke;
	c *= 0.94 + 0.12 * texture(noise_tex, p * 0.17).b;
	// higher ground catches a paler light
	c *= 0.9 + 0.2 * COLOR.g;
	// warm bare earth in worn patches, with pebbles
	float bare = mid.r * 0.8 + fine.g * 0.2;
	float earth_k = smoothstep(0.72, 0.80, bare) * (1.0 - snow);
	vec3 e = earth * (0.88 + 0.24 * fine.r);
	e = mix(e, rock, step(fine.a, 0.16) * step(0.6, fine.b) * detail);
	c = mix(c, mix(c, e, 0.4), smoothstep(0.66, 0.74, bare) * (1.0 - snow));
	c = mix(c, e, earth_k);
	// forest floor: deep moss with fallen leaves
	vec3 litter = mix(lin(vec3(0.30, 0.42, 0.18)), lin(vec3(0.50, 0.42, 0.20)), smoothstep(0.55, 0.75, fine.g));
	c = mix(c, litter, smoothstep(0.2, 0.8, COLOR.r) * 0.75 * (1.0 - snow * 0.6));
	// cliffs: layered stone on the steep banks, a lip of grass above
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float layers = textureLod(noise_tex, vec2(wpos.y * 0.07 + mid.g * 0.04, (p.x + p.y) * 0.0015), 0.0).g;
	vec3 r = rock * (0.78 + 0.42 * smoothstep(0.35, 0.65, layers));
	float cliff = smoothstep(0.17, 0.25, slope + (fine.r - 0.5) * 0.12);
	c = mix(c, r, cliff);
	// cultivated plots
	for (int i = 0; i < 4; i++) {
		if (plot_info[i].z < 0.5) { continue; }
		vec2 d = p - plot_rect[i].xy;
		float a = -plot_info[i].x;
		vec2 l = vec2(cos(a) * d.x - sin(a) * d.y, sin(a) * d.x + cos(a) * d.y);
		vec2 ed = plot_rect[i].zw - abs(l);
		if (ed.x > 0.0 && ed.y > 0.0) {
			float edge = smoothstep(0.0, 1.2, min(ed.x, ed.y));
			int kd = int(plot_info[i].y + 0.5);
			vec3 soil = lin(vec3(0.62, 0.45, 0.29)) * (0.85 + 0.3 * fine.g);
			vec3 pc;
			if (kd == 0) {
				pc = lin(mix(vec3(0.86, 0.70, 0.28), vec3(0.96, 0.84, 0.40), mid.g)) * (0.9 + 0.12 * sin(l.y * 6.0));
			} else if (kd == 1) {
				pc = mix(soil, grass_a, smoothstep(0.3, 0.45, abs(fract(l.x / 2.4) - 0.5)));
			} else if (kd == 2) {
				pc = mix(grass_b, grass_dry, 0.25) * (0.92 + 0.16 * fine.r);
			} else if (kd == 3) {
				pc = soil * (0.8 + 0.25 * sin(l.x * 7.0 + fine.r * 2.0));
			} else {
				pc = mix(grass_b, soil, 0.25 + 0.25 * step(0.5, fract(l.x * 1.6)));
			}
			c = mix(c, pc, edge * (1.0 - snow * 0.7));
			c = mix(c, soil * 0.9, (1.0 - edge) * 0.5);
		}
	}
	// snow lies on the flats and thins on the slopes
	float sn = snow * smoothstep(0.3, 0.12, slope) * (0.78 + 0.22 * fine.r);
	c = mix(c, lin(vec3(0.93, 0.95, 0.99)) * (0.9 + 0.1 * stroke), clamp(sn, 0.0, 1.0));
	// inside the walls: packed earth and cobbles
	if ((wpos.z - town_z) * town_dir < 0.0) {
		vec4 cb = texture(noise_tex, p * 0.07);
		vec3 cob = lin(mix(vec3(0.80, 0.73, 0.61), vec3(0.90, 0.84, 0.70), cb.b)) * (0.78 + 0.22 * smoothstep(0.15, 0.45, cb.a));
		c = mix(lin(vec3(0.78, 0.67, 0.48)) * (0.9 + 0.2 * fine.r), cob, smoothstep(0.4, 0.6, mid.r));
	}
	if (zone_on > 0.5 && wpos.x > zone.x && wpos.x < zone.z && wpos.z > zone.y && wpos.z < zone.w) {
		float border = step(min(min(wpos.x - zone.x, zone.z - wpos.x), min(wpos.z - zone.y, zone.w - wpos.z)), 0.8);
		c = mix(c, zone_col, 0.08 + border * 0.65);
	}
	ALBEDO = c;
	AIR_FRAGMENT;
}
