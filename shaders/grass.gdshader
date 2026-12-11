shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.3
#define AIR_SOFT 0.16
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/noise.gdshaderinc"
// The living meadow (scripts/battle/meadow.gd): one patch of tufts that wraps around the point the
// camera looks at, standing on a height texture of the field. Gusts of wind run across it, and the
// blades are flattened where soldiers stand (presence texture).
// UV.y = height along the blade (0 root, 1 tip). UV.x = 1 on flower petals.
global uniform sampler2D presence_tex : filter_linear, repeat_disable;
global uniform vec4 presence_rect;        // x0, z0, 1/width, 1/depth (0 = off)
uniform sampler2D height_tex : filter_linear, repeat_disable;   // r = ground height, g = grass allowed
uniform vec4 height_rect;
uniform vec2 center = vec2(0.0);
uniform float radius = 45.0;
uniform float grow = 1.0;                 // zoomed out: wider patch, bigger tufts
uniform float is_flower = 0.0;
uniform float bend_k = 1.0;               // smaller blades bend less
uniform float land = 0.0;                 // 1 on the campaign map: take the colours of its land
uniform float season_dry = 0.0;
varying vec3 col;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - root;
	float span = radius * grow;
	vec2 off = mod(root.xz * grow - center + span, 2.0 * span) - span;
	vec2 wp = center + off;
	vec2 tuv = (wp - height_rect.xy) * height_rect.zw;
	vec4 ht = textureLod(height_tex, tuv, 0.0);
	float keep = ht.g * step(0.0, tuv.x) * step(tuv.x, 1.0) * step(0.0, tuv.y) * step(tuv.y, 1.0);
	// no blades on the bare earth the ground paints
	float bare = textureLod(noise_tex, wp * 0.0093 + vec2(0.2, 0.6), 0.0).r * 0.8 + textureLod(noise_tex, wp * 0.031, 0.0).g * 0.2;
	keep *= 1.0 - smoothstep(0.63, 0.71, bare) * (1.0 - snow);
	keep *= 1.0 - snow * 0.72;
	// the outer ring sinks into the ground
	keep *= 1.0 - smoothstep(0.68, 0.98, length(off) / span);
	float tall = textureLod(noise_tex, wp * 0.019, 0.0).g;
	float press = 0.0;
	if (presence_rect.z > 0.0) {
		press = textureLod(presence_tex, (wp - presence_rect.xy) * presence_rect.zw, 0.0).r;
	}
	float tip = UV.y;
	local.xz *= mix(1.0, grow, 0.75) * step(0.02, keep);
	local.y *= keep * (0.65 + 0.75 * tall) * mix(1.0, grow, 0.35) * (1.0 - press * 0.72);
	if (is_flower > 0.5) {
		float patch_n = textureLod(noise_tex, wp * 0.013 + vec2(0.5, 0.2), 0.0).r;
		local *= step(0.55, patch_n) * step(snow, 0.5);
	}
	// wind: a steady lean, quick shivers and broad gusts that travel over the field
	float gust = textureLod(noise_tex, wp * 0.012 - wind.xy * TIME * 0.075, 0.0).r;
	gust = smoothstep(0.46, 0.72, gust);
	float shiver = sin(TIME * 3.1 + wp.x * 0.9 + wp.y * 0.7) * 0.5 + sin(TIME * 5.3 + wp.x * 2.3) * 0.25;
	vec2 bend = wind.xy * (0.1 + gust * 0.42 + shiver * 0.08) * wind.z;
	float k = tip * tip;
	bend *= bend_k;
	local.xz += bend * k * (0.6 + local.y / max(bend_k, 0.05));
	local.y -= dot(bend, bend) * k * 0.35 / max(bend_k, 0.05);
	VERTEX = vec3(wp.x, ht.r, wp.y) + local;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec3 base = meadow_col(wp);
	// the same strokes as on the ground
	base *= 0.9 + 0.2 * textureLod(noise_tex, vec2(wp.x * 0.045 + wp.y * 0.012, wp.y * 0.11), 0.0).g;
	if (land > 0.5) {
		// the very recipe of land.gdshader, so blades and ground melt into one another
		base = mix(grass_a, grass_b, smoothstep(0.34, 0.66, fbm3(wp * 0.018)));
		base *= 0.9 + 0.2 * textureLod(noise_tex, vec2(wp.x * 0.012 + wp.y * 0.004, wp.y * 0.034), 0.0).g;
		base = mix(base, grass_dry, smoothstep(0.55, 0.85, fbm3(wp * 0.05 + 11.0) + season_dry * 0.25) * 0.55);
		base *= 0.93 + 0.12 * vnoise(wp * 0.9);
	}
	vec3 tipc = base * vec3(1.45, 1.32, 1.0) + vec3(0.025, 0.03, 0.0);
	col = mix(base * 0.84, mix(base * 1.08, tipc, gust * 0.75 + 0.25), tip);
	if (is_flower > 0.5 && UV.x > 0.5) {
		float pick = textureLod(noise_tex, wp * 0.004 + vec2(0.13, 0.77), 0.0).g;
		col = pick < 0.35 ? vec3(0.9, 0.9, 0.82) : (pick < 0.55 ? vec3(0.95, 0.68, 0.05) : (pick < 0.75 ? vec3(0.28, 0.32, 0.9) : vec3(0.85, 0.07, 0.05)));
	}
	AIR_VERTEX(VERTEX);
}

void fragment() {
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = col;
	AIR_FRAGMENT;
}
