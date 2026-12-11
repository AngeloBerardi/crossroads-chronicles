shader_type canvas_item;
// The world seen from far off: the same chart wrapped round a turning ball, lit from one side,
// with a thin halo of air.

uniform sampler2D land : filter_linear, repeat_enable;
uniform sampler2D realms : filter_linear, repeat_enable;
uniform sampler2D fog : filter_linear, repeat_enable;
uniform float turn = 0.0;          // the longitude facing us, 0..1 once round
uniform float tilt = 0.2;          // the latitude facing us, in radians
uniform float show_realms = 1.0;
const float BALL = 0.9;            // share of the square taken by the ball

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / BALL;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) {
		float halo = smoothstep(1.11, 1.0, r);
		COLOR = vec4(0.52, 0.70, 0.95, halo * halo * 0.75);
	} else {
		float z = sqrt(max(0.0, 1.0 - r * r));
		float ct = cos(tilt);
		float st = sin(tilt);
		vec3 w = vec3(p.x, p.y * ct + z * st, -p.y * st + z * ct);
		float lat = asin(clamp(w.y, -1.0, 1.0));
		float lon = atan(w.x, w.z);
		vec2 uv = vec2(fract(turn + lon / TAU), clamp(0.5 - lat / PI, 0.001, 0.999));
		vec3 col = textureLod(land, uv, 0.0).rgb;
		vec4 rl = textureLod(realms, uv, 0.0);
		col = mix(col, rl.rgb, rl.a * show_realms);
		vec4 fg = textureLod(fog, uv, 0.0);
		col = mix(col, fg.rgb, fg.a);
		col = mix(col, vec3(0.90, 0.93, 0.97), smoothstep(1.34, 1.46, abs(lat)));
		vec3 sun = normalize(vec3(-0.45, 0.45, 0.78));
		float day = clamp(dot(vec3(p.x, p.y, z), sun), 0.0, 1.0);
		col *= 0.40 + 0.76 * day;
		col = mix(col, vec3(0.58, 0.74, 1.0), pow(1.0 - z, 2.6) * 0.65);
		COLOR = vec4(col, smoothstep(1.0, 0.993, r));
	}
}
