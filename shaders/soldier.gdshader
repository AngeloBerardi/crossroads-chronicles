shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.12
#define AIR_SOFT 0.08
#define AIR_RIM 0.75
#include "res://shaders/air.gdshaderinc"
// Soldiers drawn with MultiMesh (instance colour must be white). Vertex colour magenta = team colour,
// cyan = team accent, both already shaded per face (the shade is kept). Skin, cloth and height vary
// from man to man (from the instance phase), so a platoon is not a row of clones.
// UV.x = 1 on the weapon arm (thrust), UV.y = 1 on legs (walk swing). Animation in soldier_anim.gdshaderinc.
#include "res://shaders/soldier_anim.gdshaderinc"
uniform vec3 team0 : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 team1 : source_color = vec3(0.70, 0.18, 0.16);
uniform vec3 accent0 : source_color = vec3(0.92, 0.86, 0.7);
uniform vec3 accent1 : source_color = vec3(0.92, 0.86, 0.7);
varying vec3 col;

float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5453); }

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float team = mod(c.a, 2.0);
	float sel = step(1.5, c.a);
	float id = c.r;
	vec3 base = COLOR.rgb;
	if (base.r > 0.4 && base.g < 0.1 && base.b > 0.4) {
		// team cloth, a little faded or bright from man to man
		base = mix(team0, team1, team) * base.r * (0.9 + 0.2 * h1(id));
	} else if (base.r < 0.1 && base.g > 0.4 && base.b > 0.4) {
		base = mix(accent0, accent1, team) * base.g;
	} else if (base.r > 0.6 && base.g > 0.6 && base.b < 0.1) {
		// hair and brows: black, brown, chestnut, fair, grey
		float k = h1(id + 13.0);
		base = k < 0.3 ? vec3(0.1, 0.08, 0.07) : (k < 0.6 ? vec3(0.26, 0.17, 0.1) : (k < 0.78 ? vec3(0.42, 0.24, 0.12) : (k < 0.9 ? vec3(0.7, 0.56, 0.32) : vec3(0.55, 0.53, 0.5))));
	} else if (base.r > 0.6 && base.g > 0.35 && base.g < 0.65 && base.b < 0.1) {
		// beard: the same colour as the hair, and only on some men (the others have it folded away)
		float k = h1(id + 13.0);
		base = k < 0.3 ? vec3(0.1, 0.08, 0.07) : (k < 0.6 ? vec3(0.26, 0.17, 0.1) : (k < 0.78 ? vec3(0.42, 0.24, 0.12) : (k < 0.9 ? vec3(0.7, 0.56, 0.32) : vec3(0.55, 0.53, 0.5))));
		if (h1(id + 17.0) < 0.5) {
			VERTEX = VERTEX * vec3(0.4, 1.0, 0.4) + vec3(0.0, 0.0, 0.03);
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
	col = mix(base, vec3(1.0, 0.95, 0.75), sel * 0.3);
	float s = 0.94 + 0.12 * h1(id + 3.0);
	VERTEX *= vec3(s, s, s);
	VERTEX = soldier_anim(VERTEX, UV, c, TIME);
	// a deeper, richer palette than the model's, so figures stand out from the bright meadow
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = max(mix(vec3(lum), col, 1.18), vec3(0.0)) * 0.98;
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	ALBEDO = col;
	// a touch of their own colour, so men never sink into black in the shade
	EMISSION = col * 0.09;
	AIR_FRAGMENT;
}
