// Shared by soldier.gdshader and soldier_ink.gdshader: the animation in the vertex stage.
// INSTANCE_CUSTOM: r = phase, g = moving (0 still, up to 1.3 a walk or a trot, above a run or a
// gallop, below 0 fallen), b = blow (0..1), a = team (0/1) + 2 if selected.
// UV2 is the rig (Sculpt.pack): x = limb + w1 / 2, y = int(w2 * 100) + w3 / 2.
// Limbs: 1 fore left, 2 fore right, 3 hind left, 4 hind right, 5 neck and head, 6 tail,
// 7 horse body and rider, 8 left leg, 9 right leg, 10 left arm, 11 weapon arm, 12 upper body,
// 13 a rider's weapon arm. Without a rig, UV.y = 1 swings the legs of the small animals.

const float PI2 = 6.2831853;

// turns a point (or a normal) around the sideways axis: positive moves what hangs below forward
vec3 turn_x(vec3 p, float a) {
	float s = sin(a);
	float c = cos(a);
	return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c);
}

void joint(inout vec3 v, inout vec3 n, vec3 pivot, float a) {
	pivot.x = v.x;
	v = pivot + turn_x(v - pivot, a);
	n = turn_x(n, a);
}

// one leg through its stride: angle at the top, how far the knee folds
vec2 stride(float u, float duty, float swing, float fold) {
	if (u < duty) {
		return vec2(swing * (1.0 - 2.0 * u / duty), 0.0);
	}
	float s = (u - duty) / (1.0 - duty);
	return vec2(-swing * cos(s * 3.14159265), fold * sin(s * 3.14159265));
}

void soldier_anim(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec4 c, float time) {
	float alive = step(-0.5, c.g);
	float mv = max(c.g, 0.0);
	float blow = c.b;
	float id = c.r;
	float limb = floor(rig.x + 0.001);
	float w1 = clamp((rig.x - limb) * 2.0, 0.0, 1.0);
	float w2 = floor(rig.y + 0.001) / 100.0;
	float w3 = clamp((rig.y - floor(rig.y + 0.001)) * 2.0, 0.0, 1.0);
	float gait = mv < 0.05 ? 0.0 : (mv < 0.65 ? 1.0 : (mv < 1.3 ? 2.0 : 3.0));

	if (limb > 0.5 && limb < 7.5 || limb > 12.5) {
		// ---- horse and rider
		float freq = gait < 1.5 ? 0.95 : (gait < 2.5 ? 1.45 : 1.85);
		float t = fract(time * freq * step(0.5, gait) + id);
		float bob = 0.0;
		float pitch = 0.0;
		if (gait == 1.0) {
			bob = 0.018 * sin(t * PI2 * 2.0);
		} else if (gait == 2.0) {
			bob = 0.065 * abs(sin(t * PI2));
		} else if (gait == 3.0) {
			bob = 0.085 * (1.0 + sin(t * PI2 + 0.6));
			pitch = 0.075 * sin(t * PI2 - 0.9);
		}
		if (limb < 4.5) {
			bool fore = limb < 2.5;
			if (gait > 0.5) {
				float off = 0.0;
				float duty = 0.62;
				float swing = 0.30;
				if (gait == 1.0) {
					off = limb == 3.0 ? 0.0 : (limb == 1.0 ? 0.25 : (limb == 4.0 ? 0.5 : 0.75));
				} else if (gait == 2.0) {
					off = (limb == 1.0 || limb == 4.0) ? 0.0 : 0.5;
					duty = 0.47;
					swing = 0.40;
				} else {
					off = limb == 3.0 ? 0.0 : (limb == 4.0 ? 0.12 : (limb == 1.0 ? 0.46 : 0.58));
					duty = 0.36;
					swing = 0.62;
				}
				vec2 s = stride(fract(t + off), duty, swing, gait == 1.0 ? 0.9 : (gait == 2.0 ? 1.35 : 1.7));
				float knee = fore ? -s.y : s.y * 0.55;
				joint(v, n, vec3(0.0, fore ? 0.185 : 0.20, fore ? -0.575 : 0.70), -s.y * 0.6 * w3);
				joint(v, n, vec3(0.0, fore ? 0.56 : 0.66, fore ? -0.585 : 0.775), knee * w2);
				joint(v, n, vec3(0.0, fore ? 1.12 : 1.20, fore ? -0.56 : 0.55), s.x * w1);
			}
			// hooves stay near the ground while the body rises
			bob *= 1.0 - 0.75 * w1;
		} else if (limb < 5.5) {
			float nod = gait == 3.0 ? 0.13 * sin(t * PI2 + 1.4) : (gait == 1.0 ? 0.055 * sin(t * PI2 * 2.0) : 0.03 * sin(t * PI2 * 2.0));
			if (gait == 0.0) {
				nod = (0.035 * sin(time * 0.8 + id * 40.0) - 0.05 * max(0.0, sin(time * 0.31 + id * 17.0) - 0.7)) * alive;
			}
			joint(v, n, vec3(0.0, 1.30, -0.62), nod * w1);
			joint(v, n, vec3(0.0, 1.98, -1.08), nod * 0.6 * w2);
		} else if (limb < 6.5) {
			joint(v, n, vec3(0.0, 1.43, 0.86), -(gait == 3.0 ? 0.75 : mv * 0.22) * w1);
			v.x += sin(time * (1.6 + mv * 3.0) + id * 31.0) * 0.07 * w1 * alive;
		}
		if (limb > 12.5) {
			v.z -= blow * 0.55 * w1;
			v.y += blow * 0.10 * w1;
		}
		joint(v, n, vec3(0.0, 1.2, 0.0), pitch);
		v.y += bob;
		return;
	}

	if (limb > 7.5) {
		// ---- a man on foot
		float run = gait == 3.0 ? 1.0 : 0.0;
		float t = fract(time * mix(1.45, 2.15, run) * step(0.5, gait) + id);
		float walking = step(0.5, gait);
		if (limb < 9.5) {
			vec2 s = stride(fract(t + (limb > 8.5 ? 0.5 : 0.0)), mix(0.58, 0.42, run), mix(0.46, 0.78, run), mix(0.95, 1.55, run));
			joint(v, n, vec3(0.0, 0.51, -0.01), -s.y * w2 * walking);
			joint(v, n, vec3(0.0, 0.93, 0.0), s.x * w1 * walking);
		} else {
			if (limb < 10.5) {
				float swing = -sin(t * PI2) * mix(0.16, 0.34, run) * walking;
				joint(v, n, vec3(0.0, 1.37, 0.0), swing * w1);
			} else if (limb < 11.5) {
				v.z -= blow * 0.52 * w1;
				v.y += blow * 0.12 * w1;
			}
			joint(v, n, vec3(0.0, 0.93, 0.0), -(run * 0.16 + blow * 0.12));
			v.y += abs(sin(t * PI2)) * mix(0.035, 0.07, run) * walking + sin(time * 1.7 + id * 25.0) * 0.006 * (1.0 - walking) * alive;
		}
		return;
	}

	// ---- no rig: the legs of sheep, cows and the like, and weapons set apart
	float t = time * 9.0 + id * PI2;
	if (uv.y > 0.5) {
		float s = v.x > 0.0 ? 1.0 : -1.0;
		if (v.z > 0.35 || v.z < -0.35) { s = v.z > 0.0 ? 1.0 : -1.0; }
		v.z += sin(t) * s * 0.22 * mv * clamp(1.0 - v.y, 0.0, 1.0);
	}
	if (uv.x > 0.5) {
		v.z -= blow * 0.55;
		v.y += blow * 0.12;
	}
	v.y += abs(sin(t)) * 0.05 * mv;
}
