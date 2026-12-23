// Shared by soldier.gdshader, soldier_ink.gdshader and the wild beasts: the movement in the vertex stage.
// INSTANCE_CUSTOM: r = phase (one per man, who he is), g = moving (0 still, 1 a walk or a trot, 1.6 a run
// or a gallop, down to -1 as he falls dead), b = the deed + how far it has gone (0..1): 0-2 blows (for who
// shoots 0 = loose and load, 1 = a blow, 2 = draw), 3 struck, 4 knocked down and up again; for the dead,
// which of the three deaths; a = team (0/1) + 2 if selected + 4 * state (1 bracing, 2 cheering, 3 running for
// his life, 4 sitting) + a fraction: 0 at ease .. 0.95 weapons down.
// People have bones: UV.x above 1.5, see men.gdshaderinc. For the others UV.y between 0 and 0.5 = cloth
// that flutters. UV.x below -0.5 = a beast of the pack (scripts/battle/beasts.gd): UV holds the pivot of
// the limb, see beast_anim. UV2 is the rig (Sculpt.pack): x = limb + w1 / 2, y = int(w2 * 100) + w3 / 2.
// Limbs of the horse: 1 fore left, 2 fore right, 3 hind left, 4 hind right, 5 neck and head, 6 tail, 7 body
// and tack. Without a rig, UV.y = 1 swings the legs of the small animals.

const float PI2 = 6.2831853;
#include "res://shaders/men.gdshaderinc"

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

void turn_y(inout vec3 v, inout vec3 n, vec2 pivot, float a) {
	float s = sin(a);
	float c = cos(a);
	vec2 d = v.xz - pivot;
	v.xz = pivot + vec2(d.x * c + d.y * s, -d.x * s + d.y * c);
	n.xz = vec2(n.x * c + n.z * s, -n.x * s + n.z * c);
}

float hash1(float x) { return fract(sin(x * 127.1 + 9.7) * 43758.5453); }

// cloth that hangs: it trails behind who walks and ripples in the air
void drape(inout vec3 v, vec3 n, float k, float mv, float time, float id, float alive) {
	float wave = sin(time * (3.2 + mv * 3.6) - v.y * 7.0 + v.x * 6.0 + id * 31.0);
	// outward only: it never blows into who wears it
	v += n * (0.5 + 0.5 * wave) * k * (0.030 + 0.034 * mv) * alive;
	v.z += k * (0.12 * min(mv, 1.6) + 0.025 * wave) * alive;
	v.y += k * 0.05 * min(mv, 1.6) * alive;
}

// a beast: UV = -(4 + z, y) of the hip or of the root of the neck; UV2 as for the horse
void beast_anim(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, float gait, float t, float graze, float time, float id, float alive) {
	vec2 pv = vec2(-uv.y, -uv.x - 4.0);     // y, z
	float limb = floor(rig.x + 0.001);
	float w1 = clamp((rig.x - limb) * 2.0, 0.0, 1.0);
	float w2 = floor(rig.y + 0.001) / 100.0;
	float w3 = clamp((rig.y - floor(rig.y + 0.001)) * 2.0, 0.0, 1.0);
	float dead = 1.0 - alive;
	float bob = gait < 0.5 ? 0.0 : (gait < 1.5 ? 0.012 * sin(t * PI2 * 2.0) : 0.05 * (1.0 + sin(t * PI2 + 0.6)));
	bob *= clamp(pv.x, 0.4, 2.0);
	if (limb > 0.5 && limb < 4.5) {
		bool fore = limb < 2.5;
		float u = gait < 1.5 ? (limb == 3.0 ? 0.0 : (limb == 1.0 ? 0.25 : (limb == 4.0 ? 0.5 : 0.75)))
			: (limb == 3.0 ? 0.0 : (limb == 4.0 ? 0.12 : (limb == 1.0 ? 0.48 : 0.60)));
		vec2 s = gait < 0.5 ? vec2(0.0) : stride(fract(t + u), gait < 1.5 ? 0.62 : 0.40, gait < 1.5 ? 0.30 : 0.60, gait < 1.5 ? 0.85 : 1.5);
		s.x += dead * (hash1(id + limb) - 0.4) * 0.7;
		s.y += dead * hash1(id + limb + 3.0) * 0.9;
		float knee = fore ? -s.y : s.y * 0.6;
		joint(v, n, vec3(0.0, pv.x * 0.165, pv.y), -s.y * 0.5 * w3);
		joint(v, n, vec3(0.0, pv.x * 0.50, pv.y + (fore ? 0.0 : pv.x * 0.10)), knee * w2);
		joint(v, n, vec3(0.0, pv.x, pv.y), s.x * w1);
		bob *= 1.0 - 0.75 * w1;
	} else if (limb > 4.5 && limb < 5.5) {
		float nod = gait > 1.5 ? 0.12 * sin(t * PI2 + 1.4) : (gait > 0.5 ? 0.05 * sin(t * PI2 * 2.0) : 0.035 * sin(time * 0.9 + id * 40.0));
		nod -= graze;
		// looks around when it is at peace
		turn_y(v, n, vec2(0.0, pv.y), 0.35 * sin(time * 0.37 + id * 23.0) * smoothstep(0.6, 0.9, sin(time * 0.23 + id * 11.0)) * w1 * alive * step(gait, 0.5) * step(graze, 0.05));
		joint(v, n, vec3(0.0, pv.x, pv.y), nod * w1 * alive);
	} else if (limb > 5.5 && limb < 6.5) {
		v.x += sin(time * (1.7 + gait) + id * 31.0) * 0.16 * w1 * clamp(pv.x, 0.3, 1.5) * alive;
		joint(v, n, vec3(0.0, pv.x, pv.y), -gait * 0.30 * w1);
	} else if (limb > 6.5) {
		// the breath in the flanks
		v.x *= 1.0 + 0.012 * sin(time * 1.6 + id * 17.0) * alive;
	}
	v.y += bob * alive;
}

void soldier_anim(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec4 c, float time) {
	float dead = clamp(-c.g, 0.0, 1.0);
	float alive = 1.0 - dead;
	float mv = max(c.g, 0.0);
	float id = c.r;
	// the blow: drawn back, struck home, brought back to guard
	float style = floor(c.b + 0.001);
	float p = c.b - style;
	float wnd = smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.20, 0.36, p));
	float blow = smoothstep(0.20, 0.36, p) * (1.0 - smoothstep(0.55, 1.0, p));
	float limb = floor(rig.x + 0.001);
	float w1 = clamp((rig.x - limb) * 2.0, 0.0, 1.0);
	float w2 = floor(rig.y + 0.001) / 100.0;
	float w3 = clamp((rig.y - floor(rig.y + 0.001)) * 2.0, 0.0, 1.0);
	float gait = mv < 0.05 ? 0.0 : (mv < 0.65 ? 1.0 : (mv < 1.3 ? 2.0 : 3.0));

	if (uv.x > 1.5) {
		// a man with bones (and what he wears and holds)
		bool rides = uv.x > 11.5;
		float hf = gait < 1.5 ? 0.95 : (gait < 2.5 ? 1.45 : 1.85);
		float ht = fract(time * hf * step(0.5, gait) + id);
		float flap = uv.y > 0.01 && uv.y < 0.49 ? uv.y * 2.0 : (uv.y < -1.01 ? (-1.0 - uv.y) * 2.0 : 0.0);
		men_anim(v, n, uv, rig, c, time, rides ? ht : -1.0, gait);
		if (flap > 0.0) {
			// away from him, the right side and the lining together
			drape(v, normalize(vec3(v.x, 0.0, v.z + 0.0001)), flap, mv, time, id, alive);
		}
		if (rides) {
			float bob = 0.0;
			float pitch = 0.0;
			if (gait == 1.0) {
				bob = 0.018 * sin(ht * PI2 * 2.0);
			} else if (gait == 2.0) {
				bob = 0.065 * abs(sin(ht * PI2));
			} else if (gait == 3.0) {
				bob = 0.085 * (1.0 + sin(ht * PI2 + 0.6));
				pitch = 0.075 * sin(ht * PI2 - 0.9);
			} else if (hash1(id + 0.3) > 0.55 && style < 2.5 && rig.y < 1.0) {
				pitch = 0.30 * (wnd * 0.8 + blow);
			}
			joint(v, n, vec3(0.0, gait > 2.5 ? 1.2 : 0.9, gait > 2.5 ? 0.0 : 0.6), pitch);
			v.y += bob;
		}
		return;
	}
	if (uv.x < -0.5) {
		// a camel, an elephant, a buffalo under its rider: it rises and falls as he does
		float bf = gait < 1.5 ? 0.95 : (gait < 2.5 ? 1.45 : 1.85);
		float bt = fract(time * bf * step(0.5, gait) + id);
		beast_anim(v, n, uv, rig, min(gait, 2.0), bt, 0.0, time, id, alive);
		float mine = gait < 0.5 ? 0.0 : (gait < 1.5 ? 0.012 * sin(bt * PI2 * 2.0) : 0.05 * (1.0 + sin(bt * PI2 + 0.6))) * clamp(-uv.y, 0.4, 2.0);
		float his = gait == 1.0 ? 0.018 * sin(bt * PI2 * 2.0) : (gait == 2.0 ? 0.065 * abs(sin(bt * PI2)) : (gait == 3.0 ? 0.085 * (1.0 + sin(bt * PI2 + 0.6)) : 0.0));
		if (limb > 4.5) {
			v.y += his - mine;
		}
		if (gait == 3.0) {
			joint(v, n, vec3(0.0, 1.2, 0.0), 0.075 * sin(bt * PI2 - 0.9));
		}
		return;
	}
	if (uv.y > 0.01 && uv.y < 0.49) {
		drape(v, n, uv.y * 2.0, mv, time, id, alive);
	}

	if (limb > 0.5 && limb < 7.5) {
		// ---- the horse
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
		} else if (hash1(id + 0.3) > 0.55 && style < 2.5) {
			// a warhorse rears as its rider strikes
			pitch = 0.30 * (wnd * 0.8 + blow);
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
			} else if (dead > 0.01) {
				float a = (hash1(id + limb) - 0.35) * 0.9 * dead;
				joint(v, n, vec3(0.0, fore ? 0.56 : 0.66, fore ? -0.585 : 0.775), (fore ? -1.0 : 0.7) * hash1(id + limb + 5.0) * dead * w2);
				joint(v, n, vec3(0.0, fore ? 1.12 : 1.20, fore ? -0.56 : 0.55), a * w1);
			} else if (pitch > 0.01 && fore) {
				joint(v, n, vec3(0.0, 0.56, -0.585), -pitch * 4.0 * w2);
				joint(v, n, vec3(0.0, 1.12, -0.56), pitch * (limb < 1.5 ? 2.6 : 1.8) * w1);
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
		joint(v, n, vec3(0.0, gait > 2.5 ? 1.2 : 0.9, gait > 2.5 ? 0.0 : 0.6), pitch * (limb > 2.5 && limb < 4.5 && gait < 2.5 ? 0.0 : 1.0));
		v.y += bob;
		return;
	}

	// ---- no rig: the legs of sheep, cows and the like, and weapons set apart
	float t = time * 9.0 * alive + id * PI2;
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
