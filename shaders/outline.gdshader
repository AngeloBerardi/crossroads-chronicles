shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled;
// Full-screen pass: dark outlines where depth jumps, so the low-res 3D reads like pixel art.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength = 0.55;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lin(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float d = lin(SCREEN_UV, INV_PROJECTION_MATRIX);
	float e = 0.0;
	e += max(0.0, lin(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - d);
	e += max(0.0, lin(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - d);
	e += max(0.0, lin(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - d);
	e += max(0.0, lin(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX) - d);
	float edge = step(0.04 * d, e) * step(d, 400.0);
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	ALBEDO = c * (1.0 - edge * strength);
}
