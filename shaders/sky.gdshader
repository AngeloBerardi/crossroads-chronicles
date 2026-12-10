shader_type sky;
// The painted sky: a clean gradient, a soft sun, billowing clouds lit from the sun's side, and far
// ranges of mountains fading into the haze all around the horizon (with one great twin peak that
// helps to find the way). Everything is drawn here: no geometry.
global uniform vec3 sky_top;
global uniform vec3 sky_low;
global uniform vec3 cloud_lit;
global uniform vec3 cloud_dim;
global uniform float cloud_cover;
global uniform vec3 fog_col;
global uniform vec3 glow_col;
global uniform vec3 sun_dir;
global uniform vec3 shade_col;
global uniform vec4 wind;
global uniform float night;
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float ring(vec2 dir, float scale, float shift) {
	return textureLod(noise_tex, dir * scale + vec2(shift, shift * 0.7), 0.0).r;
}

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	float s = max(dot(d, sun_dir), 0.0);
	vec3 c = mix(sky_low, sky_top, pow(clamp(y * 1.9, 0.0, 1.0), 0.62));
	// the warm glow around the sun
	c = mix(c, glow_col, pow(s, 6.0) * 0.55 * (1.0 - clamp(y * 1.4, 0.0, 1.0)) + pow(s, 40.0) * 0.35);
	c += vec3(1.0, 0.93, 0.75) * (smoothstep(0.9993, 0.9996, s) * 1.4 + pow(s, 600.0) * 0.5);
	if (night > 0.01 && y > 0.0) {
		vec2 suv = d.xz / (y + 0.4) * 2.2;
		float st = textureLod(noise_tex, suv, 0.0).b;
		c += vec3(0.8, 0.86, 1.0) * smoothstep(0.86, 0.95, st) * night * clamp(y * 3.0, 0.0, 1.0);
	}
	// clouds on a dome: tall heaps near the horizon, scattered puffs above
	if (y > -0.02) {
		vec2 uv = d.xz / (max(y, 0.0) + 0.16) * 0.16 + wind.xy * TIME * 0.0016;
		float n = texture(noise_tex, uv).r * 0.66 + texture(noise_tex, uv * 2.7 + 0.31).g * 0.26
			+ texture(noise_tex, uv * 7.1 + 0.63).b * 0.08;
		float lo = 1.0 - cloud_cover;
		float body = smoothstep(lo, lo + 0.09, n);
		// lit from above and from the sun: compare with the density a step toward the sun
		vec2 toward = normalize(sun_dir.xz + vec2(0.001)) * 0.018;
		float n2 = texture(noise_tex, uv + toward).r * 0.66 + texture(noise_tex, (uv + toward) * 2.7 + 0.31).g * 0.26;
		float shade_k = smoothstep(-0.015, 0.055, n2 - n * 0.92);
		vec3 cc = mix(cloud_lit, cloud_dim, shade_k * 0.85);
		cc += glow_col * pow(s, 5.0) * (1.0 - body * 0.6) * 0.45;
		c = mix(c, cc, body * clamp(y * 14.0 + 0.2, 0.0, 1.0));
	}
	// far mountains: three ranges, the farthest the palest
	vec2 dir = normalize(d.xz + vec2(0.0001));
	float a = atan(dir.x, dir.y);
	float peak = exp(-pow((a - 2.55) * 7.0, 2.0)) * 0.17 + exp(-pow((a - 2.82) * 10.0, 2.0)) * 0.12;
	float h3 = 0.014 + pow(ring(dir, 0.55, 0.13), 2.0) * 0.14 + ring(dir, 2.3, 0.4) * 0.018 + peak;
	float h2 = 0.004 + pow(ring(dir, 0.8, 0.57), 2.0) * 0.092 + ring(dir, 3.7, 0.2) * 0.012;
	float h1 = -0.006 + ring(dir, 1.5, 0.81) * 0.05 + ring(dir, 6.0, 0.6) * 0.007;
	vec3 rock = mix(fog_col, shade_col * 0.55, 0.62);
	float sunside = clamp(dot(dir, normalize(sun_dir.xz + vec2(0.001))), -1.0, 1.0);
	if (y < h3) {
		vec3 m = mix(rock, fog_col, 0.62);
		float snowline = h3 - 0.022 - ring(dir, 9.0, 0.3) * 0.014;
		if (y > snowline && h3 > 0.085) {
			m = mix(m, cloud_lit, 0.7);
		}
		c = mix(m, fog_col, clamp((h3 - y) * 7.0, 0.0, 0.75));
	}
	if (y < h2) {
		vec3 m = mix(rock, fog_col, 0.42);
		// sunlit flanks
		m = mix(m, glow_col, max(sunside, 0.0) * 0.16 * step(0.5, ring(dir, 5.0, 0.9)));
		c = mix(m, fog_col, clamp((h2 - y) * 11.0, 0.0, 0.7));
	}
	if (y < h1) {
		vec3 m = mix(vec3(rock.r * 0.9, rock.g * 1.18, rock.b * 0.86), fog_col, 0.3);
		c = mix(m, fog_col, clamp((h1 - y) * 16.0, 0.0, 0.85));
	}
	if (y < -0.02) {
		c = mix(c, fog_col * 0.9, clamp((-y - 0.02) * 8.0, 0.0, 1.0));
	}
	COLOR = c;
}
