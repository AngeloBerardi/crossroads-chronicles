// Painted sunlight for the pixel-art look (global `toon`: 0 = smooth light as before, 1 = painted).
// Sunlight falls in three flat tones (shade, half light, full light) with a short edge; cast shadows
// have a firm border. The shade itself is the cool ambient colour set by Look (blue-teal), so shadows
// read as colour, not black.
// A shader that #defines TOON_JIT before including this writes `toon_jit` in fragment(): a small
// world-space noise that bends the tone borders, so they follow leaf clumps on the crowns and grass
// blades on the ground instead of straight lines.
global uniform float toon;
#ifdef TOON_JIT
varying float toon_jit;
#endif

void light() {
	float nl = dot(NORMAL, LIGHT);
	float att = ATTENUATION;
#ifdef TOON_JIT
	nl += toon_jit * toon;
	att += toon_jit * 0.8 * toon;
#endif
	float smooth_d = clamp(nl, 0.0, 1.0) * clamp(att, 0.0, 1.0);
	float tones = 0.55 * smoothstep(0.02, 0.07, nl) + 0.45 * smoothstep(0.36, 0.41, nl);
	float painted = tones * smoothstep(0.42, 0.5, att);
	DIFFUSE_LIGHT += mix(smooth_d, painted, toon) * LIGHT_COLOR / PI;
}
