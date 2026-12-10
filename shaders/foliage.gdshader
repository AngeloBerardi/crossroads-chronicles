shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.06
#define AIR_SOFT 0.2
#define AIR_RIM 0.28
#define AIR_TRANS 0.3
#include "res://shaders/air.gdshaderinc"
// Trees, bushes, crops and stones drawn with MultiMesh. Crowns are made of leaf cards that always
// face the camera, lit with the rounded normal of the whole crown, so a tree reads as a few soft
// masses of leaves.
// Vertex colour = base colour. UV.x = occlusion inside the crown (0 = not foliage), UV.y = sway.
// CUSTOM0 (cards): xy = corner (-1..1), z = half size (0 = solid geometry), w = atlas cell.
// INSTANCE_CUSTOM: r = turning yellow, g = brightness, b = phase.
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform float sway_k = 1.0;
// campaign map: xyz = the company, w = radius of the clearing around it (0 = off)
global uniform vec4 focus;
global uniform sampler2D presence_tex : filter_linear, repeat_disable;
global uniform vec4 presence_rect;
// battle: xyz = what the camera looks at, w = width of the clear line of sight (0 = off)
global uniform vec4 sight;
uniform float clears = 0.0;   // 1: this planting makes room for troops and for the eye
uniform vec3 autumn : source_color = vec3(0.90, 0.62, 0.20);
uniform float dryness = 0.0;
uniform float snow = 0.0;
varying vec3 col;
varying vec3 card_uv;   // atlas uv, 1 if a card
varying float ao;

void vertex() {
	vec3 c = COLOR.rgb;
	vec4 ic = INSTANCE_CUSTOM;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	float green = clamp((c.g - max(c.r, c.b)) * 7.0, 0.0, 1.0);
	vec3 tinted = c * (0.82 + ic.g * 0.4);
	tinted = mix(tinted, autumn * (lum * 1.9 + 0.1), green * clamp(ic.r * 0.5 + dryness, 0.0, 1.0));
	col = mix(c, tinted, max(green, 0.3));
	ao = UV.x;
	mat3 m = mat3(MODEL_MATRIX);
	float sc = max(length(m[0]), 0.001);
	// a tree standing on a platoon, or right in the line of sight, draws itself into the ground
	float keep = 1.0;
	if (clears > 0.5) {
		vec3 root = MODEL_MATRIX[3].xyz;
		if (presence_rect.z > 0.0) {
			float pr = textureLod(presence_tex, (root.xz - presence_rect.xy) * presence_rect.zw, 0.0).r;
			keep -= smoothstep(0.06, 0.34, pr);
		}
		// campaign map: a clearing travels with the company
		if (focus.w > 0.0) {
			keep = min(keep, smoothstep(focus.w * 0.75, focus.w * 1.25, length(root.xz - focus.xz)));
		}
		if (sight.w > 0.0 && PROJECTION_MATRIX[3][3] == 0.0) {
			vec3 eye = INV_VIEW_MATRIX[3].xyz;
			vec2 to = sight.xz - eye.xz;
			float along = clamp(dot(root.xz - eye.xz, to) / max(dot(to, to), 0.01), 0.0, 1.05);
			float off = length(root.xz - eye.xz - to * along);
			float ray = mix(eye.y, sight.y, along);
			float block = (1.0 - smoothstep(sight.w * 0.7, sight.w * 1.25, off)) * smoothstep(ray - 3.0, ray + 1.0, root.y + 8.0 * sc);
			block = max(block, 1.0 - smoothstep(8.0, 15.0, length(root - eye)));
			keep = min(keep, 1.0 - block);
		}
		keep = clamp(keep, 0.0, 1.0);
	}
	VERTEX *= keep;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.2 + ic.b * 6.2831 + wp.x * 0.05;
	float gust = textureLod(noise_tex, wp.xz * 0.012 - wind.xy * TIME * 0.075, 0.0).r;
	float sway = UV.y * UV.y * sway_k * wind.z * (0.6 + gust);
	vec3 move = vec3(wind.x, 0.0, wind.y) * (sin(t) * 0.5 + 0.6) * 0.16 * sway;
	card_uv = vec3(0.0);
	if (CUSTOM0.z > 0.0) {
		float cell = CUSTOM0.w;
		card_uv = vec3((CUSTOM0.xy * vec2(0.5, -0.5) + 0.5 + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5, 1.0);
		// leaves flutter: each card rocks a little on its own
		float ang = sin(t * 2.3 + VERTEX.x * 3.1 + VERTEX.z * 2.7) * 0.11 * (0.4 + gust) * step(0.001, UV.y)
			+ sin(VERTEX.x * 12.9 + VERTEX.y * 7.7 + VERTEX.z * 5.3) * 0.38;
		vec2 q = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * CUSTOM0.xy;
		vec3 off = (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * CUSTOM0.z * sc * keep;
		move += off;
		wp += off;
	}
	VERTEX += transpose(m) * move / (sc * sc);
	AIR_VERTEX(wp);
}

float dither(vec2 f) { return fract(52.9829189 * fract(dot(floor(f), vec2(0.06711056, 0.00583715)))); }

void fragment() {
	// leaves keep the rounded normal of their crown from either side (the engine turns back faces)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = col;
	if (ao > 0.01) {
		if (card_uv.z > 0.5) {
			vec4 tex = texture(leaves, card_uv.xy);
			if (tex.a < 0.45) {
				discard;
			}
			c *= 0.35 + tex.r * 0.8;
		}
		// deep and cool inside the crown, warm and light on top
		c *= mix(0.5, 1.12, ao);
		c = mix(c, c * vec3(1.22, 1.12, 0.72), smoothstep(0.72, 1.0, ao) * 0.6);
		c = mix(c, c * vec3(0.78, 0.96, 1.25), smoothstep(0.62, 0.3, ao) * 0.6);
		c = mix(c, vec3(0.8, 0.86, 0.94), snow * smoothstep(0.55, 0.95, ao));
		// never in the way: leaves right before the lens thin out
		if (PROJECTION_MATRIX[3][3] == 0.0) {
			if (smoothstep(4.0, 11.0, -VERTEX.z) < dither(FRAGCOORD.xy)) {
				discard;
			}
		}
	} else {
		c = mix(c, vec3(0.8, 0.86, 0.94), snow * 0.5 * clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0));
	}
	ALBEDO = c;
	AIR_FRAGMENT;
}
