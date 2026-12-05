// Stepped sunlight for the pixel-art look: light falls in three clear bands with a short soft edge,
// and shadows have a firm border. `toon` is a global (0 = smooth light as before, 1 = bands),
// set by PixelArt.apply from the settings.
global uniform float toon;

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float bands = 3.0;
	float x = nl * bands;
	float stepped = (floor(x) + smoothstep(0.42, 0.58, fract(x))) / bands;
	stepped = max(stepped, 0.12 * step(0.02, nl));
	float att = ATTENUATION;
	float att_s = smoothstep(0.35, 0.65, att);
	float d = mix(nl, stepped, toon) * mix(att, att_s, toon);
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
