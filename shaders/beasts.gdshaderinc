// The beasts: horses, mounts and wild ones, with bones of their own. assets/models/beast_moves.res (made by
// tools/beasts/) holds for every kind (a "set", one row of cards on top) twelve clips of 31 bones, each a turn
// (quaternion) and a point; columns 12-42 of the card row are the joints at rest, 43 the strides in metres
// (walk, trot, gallop) and the height of the hip.
// A vertex says: UV.x = -(1 + set); UV2.x = bone + 64 * other bone, UV2.y = share of the other one.
// Slots: 0 stand, 1 look about, 2 graze, 3 walk, 4 trot, 5 gallop, 6 strike, 7 flinch, 8 stumble and up
// again, 9 and 10 two deaths, 11 lie at rest.
global uniform sampler2D beasts_tex : filter_nearest, repeat_disable;

void beast_bone(Layer l, int b, inout vec4 q, inout vec3 p) {
	bool loops = l.card.w > 0.0;
	float f = loops ? fract(l.u) * l.card.z : clamp(l.u, 0.0, 1.0) * (l.card.z - 1.0);
	float f0 = floor(f + (men_smooth ? 0.0 : 0.5));
	if (loops && f0 >= l.card.z) { f0 -= l.card.z; }
	ivec2 at = ivec2(int(l.card.x) + b * 2, int(l.card.y) + int(f0));
	vec4 a = texelFetch(beasts_tex, at, 0);
	vec3 t = texelFetch(beasts_tex, at + ivec2(1, 0), 0).xyz;
	if (men_smooth) {
		float f1 = f0 + 1.0;
		if (f1 >= l.card.z) { f1 = loops ? 0.0 : f0; }
		at.y = int(l.card.y) + int(f1);
		vec4 a1 = texelFetch(beasts_tex, at, 0);
		vec3 t1 = texelFetch(beasts_tex, at + ivec2(1, 0), 0).xyz;
		float k = f - f0;
		a = normalize(mix(a, dot(a, a1) < 0.0 ? -a1 : a1, k));
		t = mix(t, t1, k);
	}
	q += (dot(q, a) < 0.0 ? -a : a) * l.w;
	p += t * l.w;
}

Layer beast_layer(int st, int slot, float u, float w) {
	Layer l;
	l.card = texelFetch(beasts_tex, ivec2(slot, st), 0);
	l.u = u;
	l.w = w;
	return l;
}

// where a bone is: up to three movements at once, their weights making one
void beast_place(int b, Layer l0, Layer l1, Layer l2, out vec4 q, out vec3 t) {
	q = vec4(0.0);
	t = vec3(0.0);
	if (l0.w > 0.002) { beast_bone(l0, b, q, t); }
	if (l1.w > 0.002) { beast_bone(l1, b, q, t); }
	if (l2.w > 0.002) { beast_bone(l2, b, q, t); }
	float s = 0.0;
	s += l0.w > 0.002 ? l0.w : 0.0;
	s += l1.w > 0.002 ? l1.w : 0.0;
	s += l2.w > 0.002 ? l2.w : 0.0;
	t /= max(s, 0.001);
	q = normalize(q);
}

void beast_skin(int st, Layer l0, Layer l1, Layer l2, vec2 rig, inout vec3 v, inout vec3 n) {
	ivec2 bones = ivec2(int(rig.x + 0.1) % 64, int(rig.x + 0.1) / 64);
	float w = clamp(rig.y, 0.0, 1.0);
	vec3 v0 = vec3(0.0);
	vec3 n0 = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float share = k == 0 ? 1.0 - w : w;
		if (share < 0.004) { continue; }
		int b = k == 0 ? bones.x : bones.y;
		vec4 q;
		vec3 t;
		beast_place(b, l0, l1, l2, q, t);
		v0 += (q_turn(q, v - texelFetch(beasts_tex, ivec2(12 + b, st), 0).xyz) + t) * share;
		n0 += q_turn(q, n) * share;
	}
	v = v0;
	n = normalize(n0);
}

// what a mount is doing, from the numbers of its rider (INSTANCE_CUSTOM). Every gait keeps its own time, so
// nothing leaps when one passes into the next. `foot` >= 0: how far it is in its stride, by the ground it covers
void mount_layers(int st, vec4 c, float time, float foot, out Layer l0, out Layer l1, out Layer l2) {
	float dead = clamp(-c.g, 0.0, 1.0);
	float id = c.r;
	float act = floor(c.b + 0.001);
	float p = c.b - act;
	float mv = c.g < 0.0 ? p * 1.7 : c.g;
	float loco = smoothstep(0.0, 0.36, mv);
	int s0 = 0;
	int s1 = 3;
	float w = loco;
	if (mv > 0.92) { s0 = 4; s1 = 5; w = smoothstep(1.05, 1.45, mv); }
	else if (mv > 0.36) { s0 = 3; s1 = 4; w = smoothstep(0.42, 0.88, mv); }
	l0 = beast_layer(st, s0, 0.0, 1.0 - w);
	l1 = beast_layer(st, s1, 0.0, w);
	float own = 0.94 + 0.12 * men_hash(id + 2.0);
	l0.u = time * (s0 == 0 ? own : 1.0) / abs(l0.card.w) + id * 5.0;
	l1.u = time / abs(l1.card.w) + id * 5.0;
	if (foot >= 0.0) {
		if (s0 != 0) { l0.u = foot; }
		l1.u = foot;
	}
	// in his place he looks about now and then; as his rider strikes a warhorse rears
	float turn = time * 0.043 * own + id * 3.0;
	float code = floor(c.a + 0.001);
	float state = floor(code / 4.0 + 0.001);
	float ready = clamp((c.a - code) * 1.06, 0.0, 1.0);
	float calm = state < 0.5 ? 1.0 - ready : (state == 2.0 || state > 3.5 ? 1.0 : 0.0);
	l2 = beast_layer(st, 1, time * own / 5.3 + id, calm * smoothstep(0.55, 0.62, fract(turn)) * (1.0 - smoothstep(0.92, 0.99, fract(turn))) * (1.0 - loco));
	if (state > 3.5) {
		// a mount left to itself: 4 lies down, 5 grazes
		l2 = beast_layer(st, state > 4.5 ? 2 : 11, time * own / 5.3 + id * 3.0, (1.0 - loco) * ready);
	}
	if (dead > 0.0) {
		l2 = beast_layer(st, act > 0.5 && act < 1.5 ? 10 : 9, dead, smoothstep(0.0, 0.16, dead));
	} else if (p > 0.0001) {
		float fade = smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.86, 1.0, p));
		if (act > 2.5) {
			l2 = beast_layer(st, act > 3.5 ? 8 : 7, p, fade * (1.0 - 0.7 * loco));
		} else if (men_hash(id + 0.3) > 0.45) {
			l2 = beast_layer(st, 6, p, fade * (1.0 - loco) * (act > 1.5 ? 0.35 : 1.0));
		}
	}
	l0.w *= 1.0 - l2.w;
	l1.w *= 1.0 - l2.w;
}

// a rider goes where the saddle goes; his chest and his head give way less than his seat
void mount_carry(int st, Layer l0, Layer l1, Layer l2, inout vec3 v, inout vec3 n) {
	vec4 q;
	vec3 t;
	beast_place(1, l0, l1, l2, q, t);
	vec3 j = texelFetch(beasts_tex, ivec2(13, st), 0).xyz;
	vec3 all = q_turn(q, v - j) + t;
	float loose = 0.60 * smoothstep(j.y + 0.35, j.y + 1.05, v.y);
	v = mix(all, v - j + t, loose);
	n = normalize(mix(q_turn(q, n), n, loose));
}
