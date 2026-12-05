shader_type spatial;
render_mode specular_disabled;
#define TOON_JIT
#include "res://shaders/toon.gdshaderinc"
// Campaign land. Vertex colour: r = farmland, g = woods, b = road verge; UV.x = height (-..1).
// Layers: sea bed, beach and wet sand, two greens and dry Mediterranean meadow, a patchwork of
// fields (wheat, young green, ploughed earth with furrows, fallow, vineyards) with hedges, the
// darker floor of the woods, alpine meadow, rock with strata on the slopes, snow on the peaks.
#include "res://shaders/noise.gdshaderinc"
uniform vec3 grass_a : source_color = vec3(0.25, 0.39, 0.13);
uniform vec3 grass_b : source_color = vec3(0.38, 0.47, 0.18);
uniform vec3 dry : source_color = vec3(0.6, 0.55, 0.32);
uniform vec3 rock : source_color = vec3(0.47, 0.44, 0.4);
uniform vec3 sand : source_color = vec3(0.84, 0.77, 0.58);
uniform float snow_line = 0.6;          // lower in winter
uniform float season_dry = 0.0;         // 1 in late summer / autumn
varying vec3 wpos;
varying vec3 wnrm;
varying float vdist;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	return mix(c, c * vec3(1.05, 1.0, 0.9), season_dry * 0.5);
}

void fragment() {
	vec2 p = wpos.xz;
	float h = UV.x;
	float near = clamp(1.0 - vdist / 260.0, 0.0, 1.0);
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	// meadows
	float macro = fbm3(p * 0.018);
	vec3 c = mix(grass_a, grass_b, smoothstep(0.3, 0.72, macro));
	float d = fbm3(p * 0.05 + 11.0);
	c = mix(c, dry, smoothstep(0.55, 0.85, d + season_dry * 0.25) * 0.55);
	c *= 0.93 + 0.12 * vnoise(p * 0.9) * (0.4 + 0.6 * near);
	// a little drier and paler on the low coastal hills
	c = mix(c, dry * 0.95, clamp((0.12 - h) * 6.0, 0.0, 1.0) * 0.25);
	// farmland
	float hedge;
	vec3 fc = fields(p, hedge);
	fc = mix(fc, vec3(0.2, 0.3, 0.12), hedge * 0.7 * (0.3 + 0.7 * near));
	c = mix(c, fc, smoothstep(0.25, 0.6, COLOR.r));
	// woods floor
	c = mix(c, mix(vec3(0.16, 0.25, 0.1), vec3(0.22, 0.27, 0.12), vnoise(p * 0.3)), smoothstep(0.1, 0.8, COLOR.g) * 0.85);
	// road verges are worn
	c = mix(c, c * vec3(1.04, 0.98, 0.86), COLOR.b * 0.4);
	// alpine meadow and rock
	float alp = smoothstep(0.36, 0.46, h);
	c = mix(c, vec3(0.38, 0.42, 0.24) * (0.9 + 0.2 * vnoise(p * 0.2)), alp * 0.7);
	float strata = vnoise(vec2(wpos.y * 0.9 + vnoise(p * 0.05) * 3.0, (p.x + p.y) * 0.02));
	vec3 rk = rock * (0.86 + 0.18 * strata) * (0.82 + 0.3 * fbm3(p * 0.35));
	rk = mix(rk, vec3(0.36, 0.38, 0.24), smoothstep(0.55, 0.3, slope) * 0.35);
	float rocky = smoothstep(0.3, 0.5, slope + (fbm3(p * 0.08) - 0.5) * 0.25) + smoothstep(0.5, 0.58, h) * 0.6;
	c = mix(c, rk, clamp(rocky, 0.0, 1.0));
	// snow on the peaks, held by the flats, cut by the steep faces
	float sn = smoothstep(snow_line - 0.03, snow_line + 0.03, h + (vnoise(p * 0.08) - 0.5) * 0.08);
	sn *= smoothstep(0.62, 0.38, slope);
	c = mix(c, vec3(0.92, 0.94, 0.97), sn);
	// beach and sea bed
	float beach = smoothstep(0.045, 0.02, h);
	vec3 sd = sand * (0.92 + 0.1 * vnoise(p * 0.7));
	sd = mix(sd, sd * 0.78, smoothstep(0.012, 0.0, h));
	c = mix(c, sd, beach * (1.0 - smoothstep(0.35, 0.55, slope)));
	c = mix(c, vec3(0.55, 0.52, 0.4), smoothstep(0.0, -0.02, h));
	// ragged, grassy borders for the painted light and the cast shadows
	toon_jit = ((1.0 - cells(wpos.xz * 2.2).x) * 0.55 + vnoise(wpos.xz * 9.0) * 0.45 - 0.5) * 0.5;
	c = mix(c, toon_vivid(c), toon);
	toon_base = c;
	ALBEDO = mix(c, vec3(1.0), toon);
	ROUGHNESS = 1.0;
}
