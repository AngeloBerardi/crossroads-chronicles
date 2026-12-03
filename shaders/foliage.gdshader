shader_type spatial;
render_mode specular_disabled, cull_disabled;
// Trees, bushes and grass tufts drawn with MultiMesh. Vertex colour = base colour, UV.y = how much the
// vertex sways (0 at the root, 1 at the top). INSTANCE_CUSTOM: r = hue shift, g = brightness, b = phase.
#include "res://shaders/noise.gdshaderinc"
uniform float wind = 1.0;
uniform vec3 dry : source_color = vec3(0.62, 0.55, 0.26);
uniform float dryness = 0.0;
varying vec3 col;

void vertex() {
	vec3 c = COLOR.rgb;
	vec4 ic = INSTANCE_CUSTOM;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	// green parts get the per-tree tint: some lighter, some darker, some turning yellow
	float green = clamp((c.g - max(c.r, c.b)) * 6.0, 0.0, 1.0);
	vec3 tinted = c * (0.82 + ic.g * 0.36);
	tinted = mix(tinted, dry * (lum * 1.6 + 0.2), green * clamp(ic.r * 0.55 + dryness, 0.0, 1.0));
	col = mix(c, tinted, max(green, 0.35));
	// a little ambient occlusion low in the crown
	col *= mix(0.78, 1.04, clamp(UV.y, 0.0, 1.0));
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + ic.b * 6.2831 + wp.x * 0.05;
	float sway = UV.y * UV.y * wind;
	VERTEX.x += (sin(t) * 0.12 + sin(t * 2.7) * 0.04) * sway;
	VERTEX.z += cos(t * 0.8) * 0.08 * sway;
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
