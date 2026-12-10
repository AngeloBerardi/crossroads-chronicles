shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/noise.gdshaderinc"
// The lists: trodden sand inside the ring, grass beyond it.
uniform float ring = 7.0;
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	AIR_VERTEX(w);
}

void fragment() {
	float r = length(w.xz);
	float n = fbm3(w.xz * 0.55);
	float fine = vnoise(w.xz * 7.0);
	vec3 sand = mix(vec3(0.66, 0.52, 0.33), vec3(0.78, 0.65, 0.43), n) * (0.93 + 0.14 * fine);
	// scuffed ground in the middle, where champions have been dragging their boots all day
	sand *= 1.0 - 0.16 * smoothstep(0.35, 0.8, fbm3(w.xz * 0.9 + 11.0)) * (1.0 - smoothstep(2.0, 5.5, r));
	float chalk = 1.0 - smoothstep(0.04, 0.09, abs(r - (ring - 0.6)));
	sand = mix(sand, vec3(0.9, 0.86, 0.76), chalk * 0.6 * step(0.35, vnoise(w.xz * 3.0)));
	vec3 grass = mix(vec3(0.27, 0.42, 0.14), vec3(0.47, 0.56, 0.20), fbm3(w.xz * 0.18)) * (0.9 + 0.2 * fine);
	ALBEDO = mix(sand, grass, smoothstep(ring + 3.4, ring + 4.6, r + (n - 0.5) * 2.0));
	AIR_FRAGMENT;
}
