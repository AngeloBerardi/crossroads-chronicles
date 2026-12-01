shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Soldiers drawn with MultiMesh (instance colour must be white). Vertex colour magenta = team colour.
// UV.x = 1 on the weapon arm (thrust), UV.y = 1 on legs (walk swing). Animation in soldier_anim.gdshaderinc.
#include "res://shaders/soldier_anim.gdshaderinc"
uniform vec3 team0 : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 team1 : source_color = vec3(0.70, 0.18, 0.16);
varying vec3 col;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float team = mod(c.a, 2.0);
	float sel = step(1.5, c.a);
	vec3 base = COLOR.rgb;
	if (COLOR.r > 0.9 && COLOR.g < 0.1 && COLOR.b > 0.9) {
		base = mix(team0, team1, team);
	}
	col = mix(base, vec3(1.0, 0.95, 0.75), sel * 0.3);
	VERTEX = soldier_anim(VERTEX, UV, c, TIME);
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
