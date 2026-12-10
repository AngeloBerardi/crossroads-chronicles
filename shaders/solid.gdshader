shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
#include "res://shaders/air.gdshaderinc"
// Plain painted things with vertex colours: flags, markers, parties on the map, roads, bridges.
uniform vec4 tint : source_color = vec4(1.0);
uniform float flutter = 0.0;   // banners: vertices far from the pole wave in the wind
varying vec3 col;

void vertex() {
	col = COLOR.rgb * tint.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (flutter > 0.0) {
		float k = clamp((abs(VERTEX.x) - 0.08) * 1.4, 0.0, 1.0) * step(1.0, VERTEX.y);
		VERTEX.z += sin(TIME * 5.5 - VERTEX.x * 5.0 + wp.x) * 0.16 * k * flutter;
		VERTEX.y += sin(TIME * 4.0 - VERTEX.x * 4.0 + wp.z) * 0.05 * k * flutter;
	}
	AIR_VERTEX(wp);
}

void fragment() {
	ALBEDO = col;
	AIR_FRAGMENT;
}
