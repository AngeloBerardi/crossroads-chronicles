shader_type spatial;
render_mode specular_disabled;
// Terrain with vertex colours, a 2-colour dither for the pixel look and the deployment zone highlight.
uniform vec4 zone = vec4(0.0);          // x0, z0, x1, z1 (world)
uniform float zone_on = 0.0;
uniform vec3 zone_col : source_color = vec3(0.85, 0.68, 0.30);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 cell = floor(wpos.xz * 1.0);
	float chk = mod(cell.x + cell.y, 2.0);
	float n = fract(sin(dot(floor(wpos.xz * 0.5), vec2(12.9898, 78.233))) * 43758.5453);
	c *= 0.94 + 0.08 * chk * step(0.5, n);
	if (zone_on > 0.5 && wpos.x > zone.x && wpos.x < zone.z && wpos.z > zone.y && wpos.z < zone.w) {
		float border = step(min(min(wpos.x - zone.x, zone.z - wpos.x), min(wpos.z - zone.y, zone.w - wpos.z)), 1.2);
		c = mix(c, zone_col, 0.12 + border * 0.5);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
