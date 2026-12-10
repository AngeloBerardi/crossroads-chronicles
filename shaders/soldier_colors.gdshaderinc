// How a man is coloured from the markers in the model: team cloth, accent, hair, beard and skin
// vary with `id` (0..1, one per man). The beard folds away on about half of them.
float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5453); }

vec3 hair_color(float id) {
	float k = h1(id + 13.0);
	return k < 0.3 ? vec3(0.1, 0.08, 0.07) : (k < 0.6 ? vec3(0.26, 0.17, 0.1) : (k < 0.78 ? vec3(0.42, 0.24, 0.12) : (k < 0.9 ? vec3(0.7, 0.56, 0.32) : vec3(0.55, 0.53, 0.5))));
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
