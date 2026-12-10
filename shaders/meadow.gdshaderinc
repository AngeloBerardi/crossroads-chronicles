// The colour of the grass at a point of the world: shared by the ground and by the blades standing
// on it, so they melt into one another. Needs noise_tex (air.gdshaderinc) included before.
uniform vec3 grass_a : source_color = vec3(0.34, 0.55, 0.17);
uniform vec3 grass_b : source_color = vec3(0.60, 0.72, 0.20);
uniform vec3 grass_dry : source_color = vec3(0.82, 0.71, 0.30);
uniform float dryness = 0.2;
uniform float snow = 0.0;

vec3 meadow_col(vec2 p) {
	float wide = textureLod(noise_tex, p * 0.0036, 0.0).r;
	float mid = textureLod(noise_tex, p * 0.0125 + vec2(0.37, 0.11), 0.0).g;
	vec3 c = mix(grass_a, grass_b, smoothstep(0.32, 0.68, wide * 0.65 + mid * 0.35));
	float dry_n = textureLod(noise_tex, p * 0.0071 + vec2(0.71, 0.43), 0.0).r;
	c = mix(c, grass_dry, smoothstep(0.64 - dryness * 0.4, 0.92 - dryness * 0.3, dry_n) * (0.55 + dryness * 0.45));
	return mix(c, vec3(0.78, 0.84, 0.92), snow);
}
