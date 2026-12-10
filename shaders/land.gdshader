shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.34
#define AIR_SOFT 0.14
#include "res://shaders/air.gdshaderinc"
// Campaign land, painted. Vertex colour: r = farmland, g = woods, b = road verge; UV.x = height (-..1).
// Layers: sea bed, beach and wet sand, bright and deep greens with golden meadows, a patchwork of
// fields with hedges, the darker floor of the woods, alpine meadow, layered cliffs, snow on the peaks.
#include "res://shaders/noise.gdshaderinc"
uniform vec3 grass_a : source_color = vec3(0.34, 0.56, 0.18);
uniform vec3 grass_b : source_color = vec3(0.58, 0.72, 0.21);
uniform vec3 dry : source_color = vec3(0.84, 0.72, 0.31);
uniform vec3 rock : source_color = vec3(0.60, 0.55, 0.47);
uniform vec3 sand : source_color = vec3(0.95, 0.85, 0.60);
uniform float snow_line = 0.6;          // lower in winter
uniform float season_dry = 0.0;         // 1 in late summer / autumn
varying vec3 wnrm;
varying float vdist;

void vertex() {
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

vec3 fields(vec2 p, out float hedge) {
	// big irregular plots: a rotated grid per region, stretched into long strips
	float ang = hash12(floor(p / 60.0)) * 3.1416;
	mat2 r = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
	vec2 q = r * p;
	vec2 size = vec2(7.0, 4.2);
	vec2 cell = floor(q / size);
	vec2 f = fract(q / size);
	float id = hash12(cell + 0.5);
	hedge = 1.0 - smoothstep(0.0, 0.06, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	vec3 c;
	if (id < 0.25) {
		c = vec3(0.78, 0.67, 0.34) * (0.92 + 0.12 * vnoise(q * 3.0));        // ripe wheat
	} else if (id < 0.45) {
		c = vec3(0.4, 0.52, 0.2) * (0.95 + 0.08 * sin(f.y * 60.0));          // young crop in rows
	} else if (id < 0.62) {
		c = vec3(0.47, 0.35, 0.24) * (0.88 + 0.14 * sin(f.x * 70.0));        // ploughed, with furrows
	} else if (id < 0.78) {
		c = vec3(0.5, 0.55, 0.27);                                            // fallow meadow
	} else if (id < 0.9) {
		float row = smoothstep(0.35, 0.5, abs(fract(f.x * 9.0) - 0.5));
		c = mix(vec3(0.27, 0.36, 0.15), vec3(0.55, 0.46, 0.3), row);         // vineyard
	} else {
		c = vec3(0.46, 0.5, 0.26) * (0.92 + 0.1 * vnoise(q * 2.0));          // orchard or olive grove (trees in code)
	}
	c = pow(min(c * 1.16, vec3(1.0)), vec3(2.0));
	return mix(c, c * vec3(1.1, 1.0, 0.82), season_dry * 0.5);
}

void fragment() {
	vec3 wpos = air_pos;
	vec2 p = wpos.xz;
	float h = UV.x;
	float near = clamp(1.0 - vdist / 260.0, 0.0, 1.0);
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	// meadows
	float macro = fbm3(p * 0.018);
	vec3 c = mix(grass_a, grass_b, smoothstep(0.34, 0.66, macro));
	// broad brush strokes
	c *= 0.9 + 0.2 * texture(noise_tex, vec2(p.x * 0.012 + p.y * 0.004, p.y * 0.034)).g;
	float d = fbm3(p * 0.05 + 11.0);
	c = mix(c, dry, smoothstep(0.55, 0.85, d + season_dry * 0.25) * 0.55);
	c *= 0.93 + 0.12 * vnoise(p * 0.9) * (0.4 + 0.6 * near);
	// a little drier and paler on the low coastal hills
	c = mix(c, dry * 0.95, clamp((0.12 - h) * 6.0, 0.0, 1.0) * 0.25);
	// farmland
	float hedge;
	vec3 fc = fields(p, hedge);
	fc = mix(fc, vec3(0.05, 0.12, 0.025), hedge * 0.7 * (0.3 + 0.7 * near));
	c = mix(c, fc, smoothstep(0.25, 0.6, COLOR.r));
	// woods floor
	c = mix(c, mix(vec3(0.045, 0.12, 0.03), vec3(0.09, 0.15, 0.035), vnoise(p * 0.3)), smoothstep(0.1, 0.8, COLOR.g) * 0.85);
	// road verges are worn
	c = mix(c, c * vec3(1.04, 0.98, 0.86), COLOR.b * 0.4);
	// alpine meadow and rock
	float alp = smoothstep(0.36, 0.46, h);
	c = mix(c, vec3(0.17, 0.25, 0.07) * (0.9 + 0.2 * vnoise(p * 0.2)), alp * 0.7);
	float strata = vnoise(vec2(wpos.y * 0.7 + vnoise(p * 0.05) * 2.0, (p.x + p.y) * 0.02));
	vec3 rk = rock * (0.74 + 0.5 * smoothstep(0.35, 0.65, strata)) * (0.9 + 0.2 * fbm3(p * 0.3));
	rk = mix(rk, vec3(0.2, 0.28, 0.06), smoothstep(0.5, 0.28, slope) * 0.4);
	float rocky = smoothstep(0.34, 0.44, slope + (fbm3(p * 0.08) - 0.5) * 0.25) + smoothstep(0.5, 0.58, h) * 0.6;
	float rk_k = clamp(rocky, 0.0, 1.0);
	// crevices run down the faces, green ledges cling to them
	float crack = texture(noise_tex, vec2((p.x - p.y) * 0.045, wpos.y * 0.012)).g;
	rk *= 0.78 + 0.44 * smoothstep(0.38, 0.62, crack);
	rk = mix(rk, grass_a * 0.7, smoothstep(0.58, 0.74, texture(noise_tex, vec2((p.x + p.y) * 0.02, wpos.y * 0.09)).r) * (1.0 - alp * 0.6));
	c = mix(c, rk, rk_k);
	// break up the flat facets of the large triangles
	vec2 bump = vec2(texture(noise_tex, p * 0.045 + wpos.y * 0.02).g, texture(noise_tex, p.yx * 0.045 - wpos.y * 0.02).g) - 0.5;
	vec3 bn = normalize(wnrm + vec3(bump.x, 0.0, bump.y) * 1.5 * rk_k);
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	// snow on the peaks, held by the flats, cut by the steep faces
	float sn = smoothstep(snow_line - 0.03, snow_line + 0.03, h + (vnoise(p * 0.08) - 0.5) * 0.08);
	sn *= smoothstep(0.62, 0.38, slope);
	c = mix(c, vec3(0.82, 0.87, 0.95), sn);
	// beach and sea bed
	float beach = smoothstep(0.045, 0.02, h);
	vec3 sd = sand * (0.92 + 0.1 * vnoise(p * 0.7));
	sd = mix(sd, sd * 0.78, smoothstep(0.012, 0.0, h));
	c = mix(c, sd, beach * (1.0 - smoothstep(0.35, 0.55, slope)));
	c = mix(c, vec3(0.34, 0.36, 0.2), smoothstep(0.0, -0.02, h));
	ALBEDO = c;
	AIR_FRAGMENT;
}
