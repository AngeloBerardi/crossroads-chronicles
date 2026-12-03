// Shared noise for the ground, land, water and foliage shaders (value noise and fbm, cheap on phones).
float n_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 n_hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(n_hash(i), n_hash(i + vec2(1.0, 0.0)), f.x), mix(n_hash(i + vec2(0.0, 1.0)), n_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm3(vec2 p) {
	float a = vnoise(p) * 0.55;
	a += vnoise(p * 2.03 + 17.1) * 0.3;
	a += vnoise(p * 4.11 + 41.7) * 0.15;
	return a;
}
// distance to the nearest jittered cell point (x) and an id for that cell (y): stones, fields, flowers
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = n_hash2(i + g);
			float d = length(g + o - f);
			if (d < best) { best = d; id = n_hash(i + g + 3.7); }
		}
	}
	return vec2(best, id);
}
// a hash without sine (same numbers on the CPU: see Places.hash12), for field layouts shared with code
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
