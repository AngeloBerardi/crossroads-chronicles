shader_type spatial;
render_mode specular_disabled, cull_disabled;
#define TOON_JIT
#include "res://shaders/toon.gdshaderinc"
// Trees, bushes and grass tufts drawn with MultiMesh. Vertex colour = base colour, UV.y = how much the
// vertex sways (0 at the root, 1 at the top). INSTANCE_CUSTOM: r = hue shift, g = brightness, b = phase.
#include "res://shaders/noise.gdshaderinc"
uniform float wind = 1.0;
// campaign map: leaves and trunks open up in a circle around the company, so it never hides
// (xyz = company position, w = radius; w = 0 everywhere else)
global uniform vec4 focus;
uniform vec3 dry : source_color = vec3(0.62, 0.55, 0.26);
uniform float dryness = 0.0;
varying vec3 col;
varying float ao;

void vertex() {
	vec3 c = COLOR.rgb;
	vec4 ic = INSTANCE_CUSTOM;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	// green parts get the per-tree tint: some lighter, some darker, some turning yellow
	float green = clamp((c.g - max(c.r, c.b)) * 6.0, 0.0, 1.0);
	vec3 tinted = c * (0.82 + ic.g * 0.36);
	tinted = mix(tinted, dry * (lum * 1.6 + 0.2), green * clamp(ic.r * 0.55 + dryness, 0.0, 1.0));
	col = mix(c, tinted, max(green, 0.35));
	// a little ambient occlusion low in the crown, more inside the leaves (UV.x from Flora.lump)
	col *= mix(0.78, 1.04, clamp(UV.y, 0.0, 1.0));
	ao = UV.x;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + ic.b * 6.2831 + wp.x * 0.05;
	float sway = UV.y * UV.y * wind;
	VERTEX.x += (sin(t) * 0.12 + sin(t * 2.7) * 0.04) * sway;
	VERTEX.z += cos(t * 0.8) * 0.08 * sway;
}

void fragment() {
	vec3 c = col;
	if (ao > 0.01) {
		// sunlit leaves turn warm and light, the shade inside the crown cool and deep
		c *= mix(0.58, 1.04, ao);
		c = mix(c, c * vec3(1.05, 1.04, 0.88), smoothstep(0.75, 1.0, ao) * 0.4);
		c = mix(c, c * vec3(0.85, 0.95, 1.1), smoothstep(0.45, 0.2, ao) * 0.5);
		// leaf clusters: a fine dappled pattern on the crown
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		c *= mix(0.9 + 0.2 * vnoise(wp.xz * 3.0 + wp.y * 2.0), 1.0, toon);
		// painted look: leaf clumps bend the light tones, and the crown edge breaks into leaves
		// leaf clumps: rounded cells at two sizes, so tone borders run along scalloped leaf clusters
		vec2 q1 = wp.xz * 1.5 + vec2(wp.y * 1.1, -wp.y * 0.8);
		vec2 q2 = wp.xz * 3.4 + vec2(-wp.y * 2.3, wp.y * 1.9);
		float leaf = (1.0 - cells(q1).x) * 0.6 + (1.0 - cells(q2).x) * 0.4;
		toon_jit = (leaf - 0.45) * 1.25;
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		if (toon > 0.5 && rim > 0.42 + leaf * 0.55) {
			discard;
		}
	} else {
		toon_jit = 0.0;
	}
	if (focus.w > 0.0) {
		vec3 fw = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float fd = length(fw.xz - focus.xz) / focus.w;
		float door = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (fw.y > focus.y + 0.4 && fd < 0.7 + 0.3 * door) {
			discard;
		}
	}
	c = mix(c, toon_vivid(c), toon);
	toon_base = c;
	ALBEDO = mix(c, vec3(1.0), toon);
	ROUGHNESS = 1.0;
}
