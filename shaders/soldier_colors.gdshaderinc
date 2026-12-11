// How a man is coloured from the markers in the model: team cloth, accent, hair, beard and skin
// vary with `id` (0..1, one per man). The beard folds away on about half of them.
float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5453); }

vec3 hair_color(float id) {
	float k = h1(id + 13.0);
	return k < 0.3 ? vec3(0.1, 0.08, 0.07) : (k < 0.6 ? vec3(0.26, 0.17, 0.1) : (k < 0.78 ? vec3(0.42, 0.24, 0.12) : (k < 0.9 ? vec3(0.7, 0.56, 0.32) : vec3(0.55, 0.53, 0.5))));
}

// a horse's hide (alpha 0.85): r = shade, g = 0 coat / 0.5 points / 1 markings, b = family of
// coats (0 any, 0.5 dark, 1 light); `id` picks the animal's own coat
vec3 horse_color(vec3 mark, float id) {
	float k = h1(id + 29.0);
	if (mark.b > 0.25 && mark.b < 0.75) {
		k = k * 0.34;
	} else if (mark.b > 0.75) {
		k = 0.6 + k * 0.4;
	}
	vec3 coat;
	vec3 points;
	if (k < 0.12) { coat = vec3(0.12, 0.10, 0.10); points = vec3(0.06, 0.05, 0.05); }
	else if (k < 0.34) { coat = vec3(0.27, 0.15, 0.09); points = vec3(0.09, 0.06, 0.05); }
	else if (k < 0.60) { coat = vec3(0.46, 0.25, 0.12); points = vec3(0.11, 0.07, 0.05); }
	else if (k < 0.76) { coat = vec3(0.56, 0.28, 0.11); points = vec3(0.40, 0.19, 0.08); }
	else if (k < 0.88) { coat = vec3(0.68, 0.52, 0.30); points = vec3(0.16, 0.11, 0.08); }
	else { coat = vec3(0.66, 0.64, 0.62); points = vec3(0.34, 0.32, 0.32); }
	vec3 white = h1(id + 41.0) < 0.45 ? vec3(0.9, 0.87, 0.82) : coat;
	vec3 out_c = mark.g < 0.75 ? mix(coat, points, clamp(mark.g * 2.0, 0.0, 1.0)) : white;
	return out_c * mark.r;
}

vec3 man_color(vec3 base, float id, vec3 team_c, vec3 accent_c, inout vec3 vert) {
	if (base.r > 0.4 && base.g < 0.1 && base.b > 0.4) {
		// team cloth, a little faded or bright from man to man
		base = team_c * base.r * (0.9 + 0.2 * h1(id));
	} else if (base.r < 0.1 && base.g > 0.4 && base.b > 0.4) {
		base = accent_c * base.g;
	} else if (base.r > 0.6 && base.g > 0.6 && base.b < 0.1) {
		base = hair_color(id);
	} else if (base.r > 0.6 && base.g > 0.35 && base.g < 0.65 && base.b < 0.1) {
		base = hair_color(id);
		if (h1(id + 17.0) < 0.5) {
			vert = vert * vec3(0.4, 1.0, 0.4) + vec3(0.0, 0.0, 0.03);
		}
	} else {
		float r = max(base.r, 0.001);
		float gr = base.g / r;
		float br = base.b / r;
		if (gr > 0.74 && gr < 0.84 && br > 0.55 && br < 0.66) {
			// skin: fair, olive or sun-tanned
			float k = h1(id + 7.0);
			vec3 tone = k < 0.35 ? vec3(0.9, 0.72, 0.58) : (k < 0.8 ? vec3(0.8, 0.6, 0.44) : vec3(0.62, 0.45, 0.32));
			base = tone * (r / 0.86);
		}
	}
	return base;
}

// every colour with alpha above 0.75 goes through here
vec3 model_color(vec4 mark, float id, vec3 team_c, vec3 accent_c, inout vec3 vert) {
	if (mark.a < 0.9) {
		return horse_color(mark.rgb, id);
	}
	return man_color(mark.rgb, id, team_c, accent_c, vert);
}
