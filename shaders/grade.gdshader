shader_type canvas_item;
// The final touch on the 3D picture: a soft bloom around bright things, a gentle warm-light /
// cool-shade grade and a faint vignette.
uniform float bloom = 0.36;
uniform float vignette = 0.2;

// takes the colour already sampled: handing TEXTURE itself to a function is an engine error
vec3 bright(vec3 c) {
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	return c * smoothstep(0.8, 1.05, l);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (bloom > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec3 b = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472;
			vec2 d = vec2(cos(a), sin(a)) * px;
			b += bright(textureLod(TEXTURE, UV + d * 3.5, 0.0).rgb) * 0.65;
			b += bright(textureLod(TEXTURE, UV + vec2(d.x * 0.866 - d.y * 0.5, d.x * 0.5 + d.y * 0.866) * 9.0, 0.0).rgb) * 0.35;
		}
		b /= 6.0;
		c = 1.0 - (1.0 - c) * (1.0 - b * bloom);
	}
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(vec3(l), c, 1.09);
	c *= mix(vec3(0.97, 1.0, 1.05), vec3(1.03, 1.01, 0.97), smoothstep(0.25, 0.75, l));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.24);
	float v = length((UV - 0.5) * vec2(1.0, 0.85));
	c *= 1.0 - vignette * smoothstep(0.42, 0.85, v);
	COLOR = vec4(c, 1.0);
}
