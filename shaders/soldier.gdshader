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
#include "res://shaders/soldier_colors.gdshaderinc"
uniform vec3 team0 : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 team1 : source_color = vec3(0.70, 0.18, 0.16);
uniform vec3 accent0 : source_color = vec3(0.92, 0.86, 0.7);
uniform vec3 accent1 : source_color = vec3(0.92, 0.86, 0.7);
varying vec3 col;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float team = mod(c.a, 2.0);
	float sel = step(1.5, c.a);
	float id = c.r;
	vec3 vert = VERTEX;
	vec3 base = COLOR.rgb;
	if (COLOR.a > 0.75) {
		base = man_color(COLOR.rgb, id, mix(team0, team1, team), mix(accent0, accent1, team), vert);
	}
	VERTEX = vert;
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
