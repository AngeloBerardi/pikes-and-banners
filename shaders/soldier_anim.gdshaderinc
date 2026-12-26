// Shared by soldier.gdshader, soldier_ink.gdshader and the wild beasts: the movement in the vertex stage.
// INSTANCE_CUSTOM: r = phase (one per man, who he is), g = moving (0 still, 1 a walk or a trot, 1.6 a run
// or a gallop, down to -1 as he falls dead), b = the deed + how far it has gone (0..1): 0-2 blows (for who
// shoots 0 = loose and load, 1 = a blow, 2 = draw), 3 struck, 4 knocked down and up again; for the dead,
// which of the three deaths + how fast he was going / 1.7 (or 3 + how far he was in getting up again);
// a = team (0/1) + 2 if selected + 4 * state (1 bracing, 2 cheering, 3 running for his life, 4 sitting)
// + a fraction 0..0.95: with no state from ease to weapons down, else how far he is into it: bracing begins
// from weapons down, cheering and sitting from ease, the flight from the run.
// `steps` (battles): INSTANCE_CUSTOM.r is where he is in his stride instead, and who he is comes from his place.
// People have bones: UV.x above 1.5, see men.gdshaderinc (a rider's UV.x also says which mount carries him:
// 16 * (1 + its set) more). UV.x below -0.5 = a beast with its own bones, see beasts.gdshaderinc. UV.y between 0
// and 0.5 = cloth that flutters. Without bones, UV.y = 1 swings the legs of the small animals.

const float PI2 = 6.2831853;
#include "res://shaders/men.gdshaderinc"
#include "res://shaders/beasts.gdshaderinc"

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

// `foot` >= 0: how far he is in his stride, told by the ground he covers, so that the foot on the ground stays
// where it is put; below 0 his legs go by the clock
void soldier_anim(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec4 c, float time, float foot) {
	float dead = clamp(-c.g, 0.0, 1.0);
	float alive = 1.0 - dead;
	float mv = max(c.g, 0.0);
	float id = c.r;
	// the blow: drawn back, struck home, brought back to guard
	float style = floor(c.b + 0.001);
	float p = c.b - style;
	float wnd = smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.20, 0.36, p));
	float blow = smoothstep(0.20, 0.36, p) * (1.0 - smoothstep(0.55, 1.0, p));
	if (uv.x > 1.5) {
		// a man with bones (and what he wears and holds)
		int mount = int(uv.x - 1.5) / 16 - 1;
		float flap = uv.y > 0.01 && uv.y < 0.49 ? uv.y * 2.0 : (uv.y < -1.01 ? (-1.0 - uv.y) * 2.0 : 0.0);
		Layer l0;
		Layer l1;
		Layer l2;
		vec2 beat = vec2(foot);
		if (mount >= 0) {
			// he keeps time with his mount
			mount_layers(mount, c, time, foot, l0, l1, l2);
			if (foot < 0.0) { beat = vec2(time / abs(texelFetch(beasts_tex, ivec2(mv < 0.5 ? 3 : 4, mount), 0).w), time / abs(texelFetch(beasts_tex, ivec2(5, mount), 0).w)) + id * 5.0; }
		}
		men_anim(v, n, uv, rig, c, time, beat);
		if (flap > 0.0) {
			// away from him, the right side and the lining together
			drape(v, normalize(vec3(v.x, 0.0, v.z + 0.0001)), flap, mv, time, id, alive);
		}
		if (mount >= 0) {
			mount_carry(mount, l0, l1, l2, v, n);
		}
		return;
	}
	if (uv.x < -0.5) {
		int st = int(-uv.x - 0.5);
		Layer l0;
		Layer l1;
		Layer l2;
		mount_layers(st, c, time, foot, l0, l1, l2);
		if (uv.y > 0.01 && uv.y < 0.49) {
			drape(v, normalize(vec3(v.x, 0.0, v.z * 0.3 + 0.0001)), uv.y * 2.0, mv, time, id, alive);
		}
		beast_skin(st, l0, l1, l2, rig, v, n);
		return;
	}
	if (uv.y > 0.01 && uv.y < 0.49) {
		drape(v, n, uv.y * 2.0, mv, time, id, alive);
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
