// Painted light: the look of the whole game (global `toon`: 1 = painted, 0 = plain light).
// Every surface is painted with three tints of its own colour instead of "colour x light":
//   full sun  -> warmer, lighter, toward lime/straw;
//   half light-> the colour itself;
//   shade and cast shadow -> cooler and bluer (green turns teal, grey stone turns slate blue).
// Shaders that include this write `toon_base` (their colour) and set
// ALBEDO = mix(colour, vec3(1.0), toon): the colour is then painted here, in light().
// With `#define TOON_JIT` they also write `toon_jit`: a scalloped world-space pattern that bends the
// tone borders into leaf clumps on the crowns and tufts of grass on the ground.
global uniform float toon;
varying vec3 toon_base;
#ifdef TOON_JIT
varying float toon_jit;
#endif

// what the faint ambient (Look.environment, pixel-art branch: colour 0.5, 0.64, 0.92 at energy 0.06,
// in linear) already adds to a white surface; painted surfaces take it off again
const vec3 TOON_AMB = vec3(0.0128, 0.0222, 0.0498);

// nature (grass, leaves, fields) painted brighter and richer than its plain-light colour
// (the tints are worked out on display colours, as a painter mixes them, then turned back to linear)
vec3 toon_srgb(vec3 c) { return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)); }
vec3 toon_lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

vec3 toon_vivid(vec3 c) {
	vec3 s = toon_srgb(c);
	float l = dot(s, vec3(0.3, 0.55, 0.15));
	return toon_lin(clamp(mix(vec3(l), s, 1.6) * 0.82, 0.0, 1.0));
}

// stone, plaster, cloth: the same tints from a slightly deeper colour, so lit walls stay warm
// sandstone instead of burning to white
vec3 toon_solid(vec3 c) {
	return toon_lin(toon_srgb(c) * 0.84);
}

vec3 toon_paint(vec3 c, float lit, float hi) {
	vec3 s = toon_srgb(c);
	vec3 shade = s * vec3(0.52, 0.72, 0.98) + vec3(0.02, 0.06, 0.13);
	vec3 mid = s * vec3(0.94, 1.0, 0.96);
	vec3 top = s * vec3(1.1, 1.1, 0.88) + vec3(0.03, 0.035, 0.0);
	return toon_lin(clamp(mix(shade, mix(mid, top, hi), lit), 0.0, 1.0));
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float att = ATTENUATION;
	if (toon < 0.5) {
		DIFFUSE_LIGHT += clamp(nl, 0.0, 1.0) * att * LIGHT_COLOR / PI;
	} else {
#ifdef TOON_JIT
		nl += toon_jit;
		att += toon_jit * 0.9;
#endif
		float sun = smoothstep(0.42, 0.5, att);
		float lit = smoothstep(0.12, 0.17, nl) * sun;
		float hi = smoothstep(0.5, 0.55, nl) * lit;
		// strength of the sun (dimmer under clouds), 1 on a clear day
		float k = clamp(dot(LIGHT_COLOR / PI, vec3(0.3333)) / 0.7, 0.35, 1.3);
		vec3 col = toon_paint(toon_base, lit, hi) * mix(0.75, 1.0, k);
		DIFFUSE_LIGHT += max(col - TOON_AMB, vec3(0.0));
	}
}
