shader_type spatial;
render_mode unshaded, cull_disabled;
// A figure sat for its portrait: the colours of the field shader under a fixed studio light
// (warm key from the upper left, cool shade, a bright edge), whatever the hour in the world.
#include "res://shaders/soldier_colors.gdshaderinc"
uniform vec3 team : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 accent : source_color = vec3(0.92, 0.86, 0.7);
uniform float man_id = 0.3;
varying vec3 col;
varying float height;

void vertex() {
	vec3 vert = VERTEX;
	// alpha below one: the colour is final (the captain, as the player chose him)
	col = COLOR.rgb;
	if (COLOR.a > 0.75) {
		col = man_color(COLOR.rgb, man_id, team, accent, vert);
	}
	VERTEX = vert;
	height = VERTEX.y;
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = max(mix(vec3(lum), col, 1.16), vec3(0.0));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float key = dot(n, normalize(vec3(-0.55, 0.55, 0.62)));
	float band = smoothstep(-0.12, 0.42, key);
	vec3 light = mix(vec3(0.42, 0.45, 0.58), vec3(1.1, 1.01, 0.89), band);
	light *= 0.9 + 0.16 * clamp(key, 0.0, 1.0);
	float edge = pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 2.6);
	light += vec3(0.9, 0.7, 0.45) * edge * smoothstep(-0.2, 0.6, n.x) * 1.1;
	ALBEDO = col * light * mix(0.62, 1.0, smoothstep(0.1, 1.3, height));
}
