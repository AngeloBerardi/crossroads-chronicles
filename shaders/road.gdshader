shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.34
#define AIR_SOFT 0.14
#include "res://shaders/air.gdshaderinc"
// Roads and lanes laid on the campaign land. Vertex colour = verge or beaten earth,
// UV.x = across the road (-1 .. 1), UV.y = along it. Seen from near: wheel ruts, stones, tufts.
varying vec3 col;
varying float vdist;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - wp;
	vdist = length(to_eye);
	// drawn a hair toward the eye, so it lies on the ground without fighting it
	wp += to_eye / max(vdist, 0.001) * clamp(0.04 + vdist * 0.0016, 0.04, 0.6);
	VERTEX = wp - MODEL_MATRIX[3].xyz;
	col = COLOR.rgb;
	AIR_VERTEX(wp);
}

void fragment() {
	vec3 c = col;
	vec2 p = air_pos.xz;
	float close = clamp(1.0 - vdist / 70.0, 0.0, 1.0);
	float side = abs(UV.x);
	float coarse = texture(noise_tex, p * 0.07).g;
	c *= 0.9 + 0.2 * coarse;
	// two wheel ruts, a little grass left between them
	float rut = smoothstep(0.12, 0.02, abs(side - 0.3 + (coarse - 0.5) * 0.08));
	c *= 1.0 - rut * 0.2 * (0.35 + 0.65 * close);
	float tuft = texture(noise_tex, p * 0.55).r;
	float grassy = max(smoothstep(0.55, 1.0, side), 0.5 * smoothstep(0.16, 0.0, side));
	c = mix(c, vec3(0.13, 0.21, 0.05), smoothstep(0.52, 0.7, tuft) * grassy * 0.85);
	// pebbles
	float pebble = texture(noise_tex, p * 1.7).b;
	c = mix(c, c * 1.55, smoothstep(0.66, 0.76, pebble) * close * 0.7);
	c *= 1.0 - smoothstep(0.34, 0.24, pebble) * close * 0.16;
	ALBEDO = c;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	AIR_FRAGMENT;
}
