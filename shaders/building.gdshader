shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define AIR_RIM 0.22
#include "res://shaders/air.gdshaderinc"
// Buildings made by Arch: the detail is drawn here, not modelled. Vertex colour = base colour,
// UV.x = surface kind, CUSTOM0 = (u, v, width, height) in units on the face (v up, from the bottom).
// Kinds: 0 plain, 1 dressed stone, 2 roof tiles, 3 plaster with windows, 4 wooden planks, 5 brick,
// 6 rubble stone, 7 straw, 8 dark opening, 9 plaster without windows, 10 cobbles.
#include "res://shaders/noise.gdshaderinc"
uniform float detail = 1.0;
uniform vec3 shutter : source_color = vec3(0.28, 0.36, 0.24);
varying vec3 col;
varying vec4 face;
varying float kind;
varying float vdist;
varying vec3 lpos;

void vertex() {
	col = COLOR.rgb;
	face = CUSTOM0;
	kind = UV.x;
	lpos = VERTEX;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

float line(float x, float w) { return 1.0 - smoothstep(0.0, w, min(x, 1.0 - x)); }

void fragment() {
	vec3 c = col;
	float near = clamp(1.0 - vdist / 220.0, 0.0, 1.0) * detail;
	vec2 uv = face.xy;
	int k = int(kind + 0.5);
	if (near > 0.01) {
		if (k == 1 || k == 5) {
			// stone blocks or bricks in courses, alternate joints
			vec2 sz = k == 1 ? vec2(0.62, 0.3) : vec2(0.24, 0.09);
			float row = floor(uv.y / sz.y);
			vec2 g = vec2(uv.x / sz.x + mod(row, 2.0) * 0.5, uv.y / sz.y);
			vec2 id = floor(g);
			vec2 f = fract(g);
			float mortar = max(line(f.x, 0.06), line(f.y, 0.1));
			c *= mix(0.86 + 0.24 * n_hash(id), 0.74, mortar * near);
			// broad stains and a little green in the old courses
			c *= 0.9 + 0.2 * vnoise(uv * 0.35);
			c = mix(c, vec3(0.42, 0.50, 0.22), smoothstep(0.64, 0.82, vnoise(uv * vec2(0.5, 0.9) + 7.0)) * smoothstep(3.0, 0.4, lpos.y) * 0.6);
		} else if (k == 2) {
			// curved terracotta tiles in columns, a shadow under each course, a little moss
			float colw = 0.2;
			float cu = fract(uv.x / colw);
			float course = fract(uv.y / 0.32);
			float shade = 0.72 + 0.34 * sin(cu * 3.1416);
			shade *= mix(1.0, 0.7, smoothstep(0.75, 1.0, course));
			float tile = n_hash(vec2(floor(uv.x / colw), floor(uv.y / 0.32)));
			c *= mix(1.0, shade * (0.88 + 0.2 * tile), near);
			c = mix(c, vec3(0.32, 0.36, 0.2), smoothstep(0.62, 0.8, vnoise(uv * 0.9)) * 0.35 * near);
		} else if (k == 3 || k == 9) {
			// plaster: stains, a darker plinth, and rows of windows with shutters and sills
			c *= 0.92 + 0.12 * vnoise(uv * 1.6) - 0.06 * smoothstep(0.5, 0.0, uv.y);
			c = mix(c, c * vec3(0.7, 0.68, 0.64), step(uv.y, 0.32) * near);
			if (k == 3) {
				float sp = 0.95;
				float n = max(1.0, floor((face.z - 0.3) / sp));
				float x0 = (face.z - n * sp) * 0.5;
				float wx = (uv.x - x0) / sp;
				float fh = 1.15;
				float fy = (uv.y - 0.55) / fh;
				float storey = floor(fy);
				if (wx > 0.0 && wx < n && fy > 0.0 && uv.y < face.w - 0.45) {
					vec2 cell = vec2(fract(wx), fract(fy));
					float win = step(0.34, cell.x) * step(cell.x, 0.66) * step(0.18, cell.y) * step(cell.y, 0.72);
					float sh = (step(0.18, cell.x) * step(cell.x, 0.34) + step(0.66, cell.x) * step(cell.x, 0.82)) * step(0.18, cell.y) * step(cell.y, 0.72);
					float sill = step(0.3, cell.x) * step(cell.x, 0.7) * step(0.12, cell.y) * step(cell.y, 0.18);
					float open = step(0.5, n_hash(vec2(floor(wx), storey) + face.zw));
					vec3 glass = mix(vec3(0.08, 0.07, 0.07), vec3(0.18, 0.16, 0.14), cell.y);
					c = mix(c, glass, win * near);
					c = mix(c, shutter * (0.85 + 0.3 * n_hash(face.zw)), sh * open * near);
					c = mix(c, vec3(0.85, 0.82, 0.76), sill * near);
				}
			}
		} else if (k == 4) {
			float pl = fract(uv.x / 0.22);
			c *= mix(1.0, (0.84 + 0.2 * n_hash(vec2(floor(uv.x / 0.22), 0.0))) * (1.0 - line(pl, 0.06) * 0.4) * (0.94 + 0.06 * vnoise(vec2(uv.x * 3.0, uv.y * 0.4))), near);
		} else if (k == 6) {
			vec2 cl = cells(uv * 2.6);
			c *= mix(1.0, (0.8 + 0.28 * cl.y) * mix(0.66, 1.0, smoothstep(0.05, 0.25, cl.x)), near);
			c = mix(c, vec3(0.28, 0.36, 0.16), smoothstep(0.66, 0.8, vnoise(uv * 0.8 + 3.0)) * 0.5 * near);
		} else if (k == 7) {
			c *= mix(1.0, 0.82 + 0.24 * vnoise(vec2(uv.x * 9.0, uv.y * 1.2)), near);
		} else if (k == 8) {
			c = vec3(0.06, 0.05, 0.05);
		} else if (k == 10) {
			vec2 cl = cells(uv * 3.0);
			c *= mix(1.0, (0.85 + 0.2 * cl.y) * mix(0.6, 1.0, smoothstep(0.05, 0.2, cl.x)), near);
		}
	}
	// weathering: darker and mossier low on every wall, warmer at the top
	c *= 0.82 + 0.18 * clamp(lpos.y * 0.3, 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = max(mix(vec3(l), c, 1.16), vec3(0.0)) * 0.96;
	ALBEDO = c;
	AIR_FRAGMENT;
}
