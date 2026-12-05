shader_type canvas_item;
// Pixel-art finish for the low-resolution 3D view (SubViewportContainer material, see PixelArt).
// Works on the small image, one texel at a time:
//   1. crisp edges: a pixel darker than a neighbour across a strong step gets darker (silhouettes),
//      a pixel brighter than the one above it gets a thin highlight (lit top edges);
//   2. a touch more saturation;
//   3. optional (strength > 0): ordered dithering and a fixed palette through a 16x16x16 table.
uniform sampler2D lut : filter_nearest;
uniform float strength = 1.0;      // 0 = untouched image, 1 = full palette
uniform float dither = 1.0;        // size of the weave, in steps of the table
uniform float edge = 0.32;         // how much darker a silhouette pixel gets
uniform float shine = 0.14;        // how much brighter a lit top edge gets
uniform float threshold = 0.11;    // luminance step that counts as an edge
uniform float saturation = 1.12;   // painted colours: a little richer than the render

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0 - 0.5;
}

vec3 tap(sampler2D tex, ivec2 p, ivec2 sz) {
	return texelFetch(tex, clamp(p, ivec2(0), sz - 1), 0).rgb;
}

void fragment() {
	ivec2 sz = textureSize(TEXTURE, 0);
	ivec2 p = ivec2(UV * vec2(sz));
	vec4 src = texelFetch(TEXTURE, p, 0);
	vec3 c = src.rgb;
	float l = luma(c);
	float lu = luma(tap(TEXTURE, p + ivec2(0, -1), sz));
	float ld = luma(tap(TEXTURE, p + ivec2(0, 1), sz));
	float ll = luma(tap(TEXTURE, p + ivec2(-1, 0), sz));
	float lr = luma(tap(TEXTURE, p + ivec2(1, 0), sz));
	// darker than a neighbour by a clear step: the dark side of a silhouette
	float dark = max(max(lu, ld), max(ll, lr)) - l;
	// the dark side of a silhouette takes a deep blue line, as in hand-drawn pixel art
	c = mix(c, c * vec3(0.42, 0.5, 0.78), edge * 2.2 * smoothstep(threshold, threshold * 2.0, dark));
	// brighter than the pixel above: a lit upper edge (roofs, helmets, shoulders)
	float lit = l - lu;
	c *= 1.0 + shine * smoothstep(threshold, threshold * 2.0, lit) * step(dark, threshold);
	c = clamp(mix(vec3(luma(c)), c, saturation), 0.0, 1.0);
	// optional: weave, then fixed palette (off by default: the painted look wants flat colour)
	if (strength > 0.0) {
		vec3 d = clamp(c + vec3(bayer(p)) * (dither / 15.0), 0.0, 1.0);
		ivec3 q = ivec3(floor(d * 15.0 + 0.5));
		vec3 pal = texelFetch(lut, ivec2(q.r + q.b * 16, q.g), 0).rgb;
		c = mix(c, pal, strength);
	}
	COLOR = vec4(c, 1.0);
}
