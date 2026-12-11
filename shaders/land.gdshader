shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.34
#define AIR_SOFT 0.14
#include "res://shaders/air.gdshaderinc"
// Campaign land, painted. Vertex colour: r = farmland, g = woods, b = road verge; UV.x = height (-..1);
// UV2 = the climate of the spot (how warm, how wet: Mappa.biome), which paints deserts, steppes,
// savannahs, rainforests, northern woods and tundra, and lays snow where it is cold.
// Layers: sea bed, beach and wet sand, bright and deep greens with golden meadows, a patchwork of
// fields with hedges, the darker floor of the woods, alpine meadow, layered cliffs, snow on the peaks.
#include "res://shaders/noise.gdshaderinc"
uniform vec3 grass_a : source_color = vec3(0.34, 0.56, 0.18);
uniform vec3 grass_b : source_color = vec3(0.58, 0.72, 0.21);
uniform vec3 dry : source_color = vec3(0.84, 0.72, 0.31);
uniform vec3 rock : source_color = vec3(0.55, 0.52, 0.47);
uniform vec3 sand : source_color = vec3(0.95, 0.85, 0.60);
uniform float snow_line = 0.6;          // lower in winter
uniform float season_dry = 0.0;         // 1 in late summer / autumn
uniform vec2 climate = vec2(-1.0);       // when set (>= 0): one climate for the whole mesh, for scenes with no UV2 (the title page)
varying vec3 wnrm;
varying float vdist;

void vertex() {
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

// 0..1: how much of a climate this spot is (soft edges between lands of the sun and of the rain)
float band(float v, float lo, float hi) {
	return smoothstep(lo - 0.04, lo + 0.04, v) * (1.0 - smoothstep(hi - 0.04, hi + 0.04, v));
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
	// the climate paints over the green of home (the borders wander with the noise)
	vec2 clim = climate.x >= 0.0 ? climate : UV2;
	float t = clim.x + (macro - 0.5) * 0.07;
	float m = clim.y + (d - 0.5) * 0.09;
	float shade = 0.85 + 0.3 * texture(noise_tex, p * 0.021 + 0.13).r;
	float hot = smoothstep(0.64, 0.72, t);
	float temperate = band(t, 0.40, 0.68);
	float des = hot * (1.0 - smoothstep(0.24, 0.32, m));
	float sav = hot * band(m, 0.28, 0.56);
	float jun = smoothstep(0.68, 0.76, t) * smoothstep(0.52, 0.60, m);
	float ste = temperate * (1.0 - smoothstep(0.30, 0.38, m));
	float med = smoothstep(0.51, 0.59, t) * (1.0 - smoothstep(0.68, 0.76, t)) * band(m, 0.34, 0.52) + smoothstep(0.64, 0.72, t) * (1.0 - smoothstep(0.68, 0.76, t)) * smoothstep(0.52, 0.60, m);
	float bor = band(t, 0.17, 0.40) * smoothstep(0.16, 0.24, m);
	float tun = max(1.0 - smoothstep(0.13, 0.21, t), band(t, 0.17, 0.40) * (1.0 - smoothstep(0.16, 0.24, m)));
	c = mix(c, mix(vec3(0.30, 0.34, 0.07), vec3(0.50, 0.40, 0.12), smoothstep(0.35, 0.65, d)) * shade, clamp(med, 0.0, 1.0) * 0.7);
	c = mix(c, mix(vec3(0.46, 0.38, 0.10), vec3(0.66, 0.50, 0.19), smoothstep(0.35, 0.65, d)) * shade, ste * 0.92);
	vec3 dune = mix(vec3(0.84, 0.55, 0.22), vec3(0.93, 0.70, 0.34), smoothstep(0.3, 0.7, macro));
	dune *= 0.92 + 0.16 * smoothstep(0.35, 0.65, texture(noise_tex, vec2(p.x * 0.030 + p.y * 0.012, p.y * 0.075)).g);
	c = mix(c, dune, des * 0.97);
	c = mix(c, mix(vec3(0.56, 0.36, 0.07), vec3(0.45, 0.40, 0.08), smoothstep(0.4, 0.6, d)) * shade, sav * 0.9);
	c = mix(c, mix(vec3(0.015, 0.17, 0.035), vec3(0.08, 0.29, 0.05), smoothstep(0.35, 0.65, macro)) * shade, jun * 0.9);
	c = mix(c, mix(vec3(0.045, 0.15, 0.075), vec3(0.14, 0.24, 0.09), smoothstep(0.35, 0.65, macro)) * shade, bor * 0.85);
	vec3 moor = mix(vec3(0.24, 0.23, 0.13), vec3(0.36, 0.31, 0.22), smoothstep(0.35, 0.65, d));
	moor = mix(moor, vec3(0.30, 0.14, 0.09), smoothstep(0.58, 0.74, texture(noise_tex, p * 0.047 + 0.7).r) * 0.7);  // lichens
	moor = mix(moor, vec3(0.80, 0.86, 0.93), smoothstep(0.52, 0.66, fbm3(p * 0.03 + 4.0) + (0.12 - clim.x) * 1.8));   // old snow
	c = mix(c, moor, tun * 0.93);
	float barren = clamp(des + tun, 0.0, 1.0);
	// farmland
	float hedge;
	vec3 fc = fields(p, hedge);
	fc = mix(fc, vec3(0.05, 0.12, 0.025), hedge * 0.7 * (0.3 + 0.7 * near));
	c = mix(c, fc, smoothstep(0.25, 0.6, COLOR.r));
	// woods floor
	c = mix(c, mix(vec3(0.045, 0.12, 0.03), vec3(0.09, 0.15, 0.035), vnoise(p * 0.3)), smoothstep(0.1, 0.8, COLOR.g) * 0.85 * (1.0 - clamp(barren + sav + ste, 0.0, 1.0) * 0.9));
	// road verges are worn
	c = mix(c, c * vec3(1.04, 0.98, 0.86), COLOR.b * 0.4);
	// alpine meadow and rock
	float alp = smoothstep(0.36, 0.46, h);
	c = mix(c, vec3(0.17, 0.25, 0.07) * (0.9 + 0.2 * vnoise(p * 0.2)), alp * 0.7 * (1.0 - clamp(barren + sav, 0.0, 1.0)));
	// the walls of rock are painted from the side they face, or their marks would run down in streaks
	float facing = smoothstep(0.35, 0.65, abs(wnrm.x) / (abs(wnrm.x) + abs(wnrm.z) + 0.001));
	vec2 wall = vec2(mix(p.x, p.y, facing), wpos.y);
	float steep = smoothstep(0.2, 0.45, slope);
	// broad soft blotches of lighter and darker stone and faint level beds; each mark is read
	// from above and from the side, and the two are mixed by how steep it is. Only the smooth
	// channel of the noise: anything sharper, stretched on a cliff, turns into lines
	float blotch = mix(texture(noise_tex, p * 0.013).r, texture(noise_tex, wall * 0.013).r, steep);
	float grainy = mix(texture(noise_tex, p * 0.057 + 0.41).r, texture(noise_tex, wall * 0.057 + 0.41).r, steep);
	float strata = texture(noise_tex, vec2(wall.x * 0.003, wall.y * 0.021)).r;
	vec3 stone_col = mix(rock, vec3(0.55, 0.27, 0.12), clamp(des + sav * 0.6, 0.0, 1.0));   // red rock in the sun
	vec3 rk = stone_col * (0.78 + 0.44 * blotch) * (0.9 + 0.2 * grainy) * (1.0 + (strata - 0.5) * 0.2 * steep);
	rk = mix(rk, vec3(0.2, 0.28, 0.06), smoothstep(0.5, 0.28, slope) * 0.4 * (1.0 - barren));
	float rocky = smoothstep(0.34, 0.44, slope + (fbm3(p * 0.08) - 0.5) * 0.25) + smoothstep(0.5, 0.58, h) * 0.6;
	float rk_k = clamp(rocky, 0.0, 1.0);
	// green ledges cling to the gentler faces
	float ledge = smoothstep(0.55, 0.72, texture(noise_tex, p * 0.033 + vec2(0.31, 0.57)).r) * smoothstep(0.7, 0.4, slope);
	rk = mix(rk, grass_a * 0.7, ledge * (1.0 - alp * 0.6) * (1.0 - barren));
	c = mix(c, rk, rk_k);
	// break up the flat facets of the large triangles
	vec2 bump = mix(vec2(texture(noise_tex, p * 0.031).r, texture(noise_tex, p.yx * 0.031 + 0.5).r),
		vec2(texture(noise_tex, wall * 0.031).r, texture(noise_tex, wall.yx * 0.031 + 0.5).r), steep) - 0.5;
	vec3 bn = normalize(wnrm + vec3(bump.x, 0.0, bump.y) * 0.8 * rk_k);
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	// snow on the peaks, held by the flats, cut by the steep faces
	// (low in the cold lands, out of reach under the desert sun)
	float line = snow_line + (clim.x - 0.55) * 0.75;
	float sn = smoothstep(line - 0.03, line + 0.03, h + (vnoise(p * 0.08) - 0.5) * 0.08);
	sn *= smoothstep(0.62, 0.38, slope);
	c = mix(c, vec3(0.82, 0.87, 0.95), sn);
	// seen from near the ground comes alive: clumps, bare patches, little stones and flowers
	float close = clamp(1.0 - vdist / 55.0, 0.0, 1.0);
	if (close > 0.0) {
		float soil = (1.0 - sn) * (1.0 - rk_k);
		float clump = texture(noise_tex, p * 0.23).g;
		float fine = texture(noise_tex, p * 0.9 + vec2(0.37, 0.19)).r;
		c *= 1.0 + close * (1.0 - rk_k) * ((clump - 0.5) * 0.34 + (fine - 0.5) * 0.28);
		float earth = smoothstep(0.62, 0.72, texture(noise_tex, p * 0.11 + vec2(0.61, 0.23)).r);
		c = mix(c, vec3(0.2, 0.13, 0.07), earth * close * soil * 0.35 * (1.0 - COLOR.g));
		float grain = texture(noise_tex, p * 2.3).b;
		c = mix(c, vec3(0.42, 0.39, 0.33), smoothstep(0.7, 0.78, grain) * close * 0.25 * (1.0 - rk_k));
		// flower heads in patches (texture reads only: cheap enough for a phone's whole screen)
		float bloom = smoothstep(0.74, 0.8, texture(noise_tex, p * 1.35 + vec2(0.17, 0.71)).b) * smoothstep(0.52, 0.66, texture(noise_tex, p * 0.045).g);
		vec3 petal = texture(noise_tex, p * 0.08).r < 0.5 ? vec3(0.8, 0.8, 0.7) : vec3(0.9, 0.6, 0.05);
		c = mix(c, petal, bloom * close * soil * (1.0 - COLOR.g) * (1.0 - smoothstep(0.25, 0.6, COLOR.r)) * (1.0 - barren));
		// the faces of the rock show their layers and cracks
		float layer = mix(texture(noise_tex, p * 0.23).r, texture(noise_tex, wall * 0.23).r, steep);
		c *= 1.0 + close * rk_k * (layer - 0.5) * 0.24;
	}
	// beach and sea bed
	float beach = smoothstep(0.045, 0.02, h);
	vec3 sd = sand * (0.92 + 0.1 * vnoise(p * 0.7));
	sd = mix(sd, sd * 0.78, smoothstep(0.012, 0.0, h));
	c = mix(c, sd, beach * (1.0 - smoothstep(0.35, 0.55, slope)));
	c = mix(c, vec3(0.34, 0.36, 0.2), smoothstep(0.0, -0.02, h));
	ALBEDO = c;
	AIR_FRAGMENT;
}
