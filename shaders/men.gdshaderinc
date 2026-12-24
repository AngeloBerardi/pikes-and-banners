// The men: bodies with bones, moved by real movements. assets/models/moves.res holds, for every
// way of being armed (a "set") and every deed (a "slot"), the frames of a clip: 37 bones (22 of the body,
// 4 carried things, 8 panels of the skirt, 2 of the cloak, the scabbard), each a turn (quaternion) and a point. Its first rows are the cards of the clips, row 15 the joints at rest.
// A vertex says: UV.x = 2 + set, UV.y (.01 to .49) = how much it flutters; UV2.x = bone + 64 * other
// bone, UV2.y = weight of the other one + the lift of a tall mount (whole part: 2 cm steps up, and
// 128 times 6 cm steps forward).
// Slots: 0 ready, 1 at ease, 2 walk, 3 run, 4-6 three deeds (blows; for who shoots 4 = loose and
// load, 5 = a blow, 6 = draw), 7 struck, 8 knocked down and up again, 9 braced, 10 cheering,
// 11 running for his life, 12-14 three deaths, 15 sitting on the grass.
global uniform sampler2D moves_tex : filter_nearest, repeat_disable;
// false: the nearest frame is enough (far platoons, shadows)
uniform bool men_smooth = true;

struct Layer { vec4 card; float u; float w; };

void men_bone(Layer l, int b, inout vec4 q, inout vec3 p) {
	bool loops = l.card.w > 0.0;
	float f = loops ? fract(l.u) * l.card.z : clamp(l.u, 0.0, 1.0) * (l.card.z - 1.0);
	float f0 = floor(f + (men_smooth ? 0.0 : 0.5));
	if (loops && f0 >= l.card.z) { f0 -= l.card.z; }
	ivec2 at = ivec2(int(l.card.x) + b * 2, int(l.card.y) + int(f0));
	vec4 a = texelFetch(moves_tex, at, 0);
	vec3 t = texelFetch(moves_tex, at + ivec2(1, 0), 0).xyz;
	if (men_smooth) {
		float f1 = f0 + 1.0;
		if (f1 >= l.card.z) { f1 = loops ? 0.0 : f0; }
		at.y = int(l.card.y) + int(f1);
		vec4 a1 = texelFetch(moves_tex, at, 0);
		vec3 t1 = texelFetch(moves_tex, at + ivec2(1, 0), 0).xyz;
		float k = f - f0;
		a = normalize(mix(a, dot(a, a1) < 0.0 ? -a1 : a1, k));
		t = mix(t, t1, k);
	}
	q += (dot(q, a) < 0.0 ? -a : a) * l.w;
	p += t * l.w;
}

vec3 q_turn(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

float men_hash(float x) { return fract(sin(x * 127.1 + 9.7) * 43758.5453); }

// where a bone is now: what he does over how he stands or goes. Bones 22 and 23 are told from the hand and from
// the forearm that carry them, so that they stay in the hand while one movement passes into another
void men_place(int b, Layer b0, Layer b1, Layer over, float loco, bool second, bool legs_free, out vec4 q, out vec3 t) {
	q = vec4(0.0);
	t = vec3(0.0);
	bool carried = b == 22 || b == 23;
	// who strikes on the march keeps marching with his legs
	bool low = b == 0 || (b > 13 && b < 22) || (b > 25 && b != 34 && b != 35);
	float ow = over.w * (low && legs_free ? 1.0 - loco : 1.0);
	if (ow < 0.999) {
		if (b0.w > 0.002) { men_bone(b0, b, q, t); }
		if (b1.w > 0.002) { men_bone(b1, b, q, t); }
		q = normalize(q);
	}
	if (ow > 0.001) {
		vec4 q1 = vec4(0.0);
		vec3 t1 = vec3(0.0);
		Layer o = over;
		o.w = 1.0;
		men_bone(o, b, q1, t1);
		if (!low && !carried && loco > 0.01 && legs_free) {
			// the trunk of the blow set on the hips of the march
			vec4 qz = vec4(0.0);
			vec3 h0 = vec3(0.0);
			vec3 h1 = vec3(0.0);
			men_bone(o, 0, qz, h1);
			// (a structure cannot be picked with ? : here)
			Layer m = b0;
			if (second) { m = b1; }
			m.w = 1.0;
			men_bone(m, 0, qz, h0);
			t1 += (h0 - h1) * loco;
		}
		if (ow < 0.999) {
			q = normalize(mix(q, dot(q, q1) < 0.0 ? -q1 : q1, ow));
			t = mix(t, t1, ow);
		} else {
			q = normalize(q1);
			t = t1;
		}
	}
}

// `beat` >= 0: a rider, who keeps time with his mount: how far it is in its trot and in its gallop
void men_anim(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec4 c, float time, vec2 beat) {
	int st = int(uv.x - 1.5) % 16;
	bool rides = st >= 10;
	bool shoots = (st >= 5 && st <= 8) || st >= 12;
	float dead = clamp(-c.g, 0.0, 1.0);
	float mv = max(c.g, 0.0);
	float id = c.r;
	float act = floor(c.b + 0.001);
	float p = c.b - act;
	float code = floor(c.a + 0.001);
	float ready = clamp((c.a - code) * 1.06, 0.0, 1.0);
	float state = floor(code / 4.0 + 0.001);

	// what he is doing, in layers
	Layer base[2];
	Layer over;
	over.w = 0.0;
	float loco = clamp(mv / 0.38, 0.0, 1.0);
	float run = clamp((mv - 1.05) / 0.4, 0.0, 1.0);
	int rest_slot = state == 1.0 ? 9 : (state == 2.0 ? 10 : (state == 4.0 ? 15 : (ready > 0.5 ? 0 : 1)));
	int s0 = rest_slot;
	int s1 = rest_slot;
	float w1 = 0.0;
	if (loco > 0.999) {
		s0 = state == 3.0 ? 11 : 2;
		if (run > 0.001 && state != 3.0) { s1 = 3; w1 = run; }
	} else if (loco > 0.001) {
		s1 = state == 3.0 ? 11 : (run > 0.5 ? 3 : 2);
		w1 = loco;
	} else if (state < 0.5 || state == 3.0) {
		// from ease to guard: a ripple along the line, the weapons come down one after the other
		s0 = 1; s1 = 0; w1 = ready;
	}
	base[0].card = texelFetch(moves_tex, ivec2(s0, st), 0);
	base[1].card = texelFetch(moves_tex, ivec2(s1, st), 0);
	base[0].w = 1.0 - w1;
	base[1].w = w1;
	float own = 0.92 + 0.16 * men_hash(id + 5.0);
	base[0].u = time * own / abs(base[0].card.w) + id * 7.0;
	base[1].u = time * own / abs(base[1].card.w) + id * 7.0;
	if (beat.x >= 0.0 && s0 == 2) { base[0].u = beat.x; }
	if (beat.x >= 0.0 && s1 == 2) { base[1].u = beat.x; }
	if (beat.y >= 0.0 && (s1 == 3 || s1 == 11)) { base[1].u = beat.y; }
	if (beat.y >= 0.0 && s0 == 11) { base[0].u = beat.y; }
	if (dead > 0.0) {
		over.card = texelFetch(moves_tex, ivec2(12 + int(act), st), 0);
		over.u = dead;
		over.w = smoothstep(0.0, 0.10, dead);
	} else if (p > 0.0001) {
		int slot = 4 + int(act);
		over.card = texelFetch(moves_tex, ivec2(slot, st), 0);
		over.u = p;
		over.w = slot > 6 ? smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.88, 1.0, p))
			: (shoots && slot != 5 ? 1.0 : smoothstep(0.0, 0.07, p) * (1.0 - smoothstep(0.90, 1.0, p)));
	}

	ivec2 bones = ivec2(int(rig.x + 0.1) % 64, int(rig.x + 0.1) / 64);
	float lift = floor(rig.y + 0.0005);
	float w = clamp(rig.y - lift, 0.0, 1.0);
	vec3 v0 = vec3(0.0);
	vec3 n0 = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float share = k == 0 ? 1.0 - w : w;
		if (share < 0.004) { continue; }
		int b = k == 0 ? bones.x : bones.y;
		vec3 p1 = v;
		vec3 m1 = n;
		for (int step = 0; step < 2; step++) {
			vec4 q;
			vec3 t;
			men_place(b, base[0], base[1], over, loco, w1 > 0.5, dead <= 0.0 && act < 3.5, q, t);
			p1 = q_turn(q, p1 - texelFetch(moves_tex, ivec2(b, 15), 0).xyz) + t;
			m1 = q_turn(q, m1);
			if (b != 22 && b != 23) { break; }
			b = b == 22 ? 13 : (st == 5 || st == 12 ? 9 : 8);
		}
		v0 += p1 * share;
		n0 += m1 * share;
	}
	v = v0;
	n = normalize(n0);
	v.y += mod(lift, 128.0) * 0.02;
	v.z -= floor(lift / 128.0) * 0.06;
}
