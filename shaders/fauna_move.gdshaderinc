// How the beasts live (shared by the body and its ink outline). Those with bones (UV.x < -0.5: the pack and
// the horse) stroll along a ring of their own, stop, graze, look about, lie down to rest; the small ones
// built in code stir where they stand (UV.y = 1 on the legs, UV.x = 0.5 on neck and head, UV.x = 1 on wings).
#include "res://shaders/soldier_anim.gdshaderinc"
global uniform vec4 focus;

// a day in small: a walk as long as `walk` of the round, then a halt. How far it has gone is written in full,
// so the feet fall where they must whatever the pace
void beast_life(int st, float id, float t, float near, out Layer l0, out Layer l1, out Layer l2, out float gone, out float ring) {
	vec4 stride = texelFetch(beasts_tex, ivec2(43, st), 0);
	float round_t = 24.0 + 16.0 * men_hash(id + 1.7);
	float clock = t / round_t + id * 17.0;
	float lap = floor(clock);
	float q = clock - lap;
	float luck = men_hash(id * 3.1 + mod(lap, 61.0));
	float mood = men_hash(id * 5.3 + mod(lap, 53.0) + 0.5);
	const float walk = 0.40;
	float walk_secs = texelFetch(beasts_tex, ivec2(3, st), 0).w;
	// every round it goes as far: only the haste changes the step
	float pace_top = 1.05 * stride.x / walk_secs;
	float far = 0.5 * pace_top * walk * round_t;
	float x = clamp(q / walk, 0.0, 1.0);
	gone = far * (mod(lap, 512.0) + x - sin(x * PI2) / PI2);
	ring = clamp(stride.w * 1.7, 0.8, 2.6);
	float speed = 0.5 - 0.5 * cos(x * PI2);
	l0 = beast_layer(st, 0, t / 5.3 + id * 9.0, 1.0);
	l1 = l0;
	l1.w = 0.0;
	l2 = l1;
	if (x < 1.0) {
		float go = smoothstep(0.02, 0.22, speed);
		l1 = beast_layer(st, 3, gone / stride.x + id * 3.0, go);
		l0.w = 1.0 - go;
	} else {
		float h = (q - walk) / (1.0 - walk);
		bool hunts = st >= 12 && st != 14;
		int slot = hunts ? (mood < 0.42 ? 11 : (mood < 0.62 ? 2 : (mood < 0.85 ? 1 : 0))) : (mood < 0.62 ? 2 : (mood < 0.78 ? 1 : (mood < 0.93 ? 11 : 0)));
		float slow = slot == 11 ? 0.16 : 0.09;
		float w = smoothstep(0.02, 0.02 + slow, h) * (1.0 - smoothstep(0.98 - slow, 0.98, h));
		l1 = beast_layer(st, slot, t / 5.3 + luck, slot == 0 ? 0.0 : w);
		l0.w = 1.0 - l1.w;
	}
	// who sees the company come near lifts his head
	float calm = x < 1.0 ? l0.w : 1.0;
	l2 = beast_layer(st, 1, t / 5.3 + id * 3.0, near * calm);
	l0.w *= 1.0 - near;
	l1.w *= x < 1.0 ? 1.0 : 1.0 - near;
}

void fauna_move(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec3 root, float t) {
	float id = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float phase = id * PI2;
	if (uv.x < -0.5) {
		int st = int(-uv.x - 0.5);
		Layer l0;
		Layer l1;
		Layer l2;
		float gone;
		float ring;
		float near = focus.w > 0.0 ? 1.0 - smoothstep(14.0, 26.0, distance(root.xz, focus.xz)) : 0.0;
		beast_life(st, id, t, near, l0, l1, l2, gone, ring);
		beast_skin(st, l0, l1, l2, rig, v, n);
		float side = fract(id * 7.0) > 0.5 ? 1.0 : -1.0;
		float turn = gone / ring + phase;
		turn_y(v, n, vec2(0.0), -turn * side);
		v.xz += ring * vec2(cos(turn), side * sin(turn)) * -side;
		return;
	}
	if (uv.x > 1.5) {
		// a peasant at his work: four strokes of the hoe, then he straightens up and turns to the next clod
		float beat = t * (0.26 + 0.05 * id) + phase;
		float set_of = beat / 5.0;
		float q = fract(set_of);
		float strokes = q < 0.2 ? 0.0 : clamp(fract(beat), 0.002, 0.99);
		float turning = smoothstep(0.04, 0.16, q);
		float shuffles = smoothstep(0.02, 0.06, q) * (1.0 - smoothstep(0.14, 0.18, q));
		soldier_anim(v, n, uv, rig, vec4(id, 0.34 * shuffles, strokes, 0.0), t, -1.0);
		turn_y(v, n, vec2(0.0), phase + (floor(set_of) + turning) * 0.9);
		return;
	}
	// the small ones: they stay, glance about by quick starts, bend to the ground, then hop on to another spot
	float round_t = 8.0 + 8.0 * men_hash(id + 2.3);
	float clock = t / round_t + id * 11.0;
	float lap = floor(clock);
	float x = clamp((clock - lap) / 0.24, 0.0, 1.0);
	float going = sin(x * 3.14159);
	float gone = 1.5 * (mod(lap, 512.0) + smoothstep(0.0, 1.0, x));
	float hop = abs(sin(x * 3.14159 * 4.0)) * going;
	float still = 1.0 - smoothstep(0.0, 0.3, going);
	v.xz *= 1.0 + 0.014 * sin(t * 2.1 + phase);
	if (uv.y > 0.5) {
		float side = v.x < 0.0 ? 0.0 : 3.14159;
		v.z += sin(x * 3.14159 * 8.0 + side) * 0.10 * clamp(1.0 - v.y * 1.6, 0.0, 1.0) * going;
	}
	if (uv.x > 0.4 && uv.x < 0.6) {
		float look = t * 0.55 + phase;
		float a = mix(men_hash(floor(look) * 0.37 + id), men_hash(floor(look + 1.0) * 0.37 + id), smoothstep(0.80, 0.95, fract(look))) - 0.5;
		turn_y(v, n, vec2(0.0, -0.1), a * 1.7 * still);
	}
	if (uv.x > 0.9) {
		// wings half open on the hop, and stretched now and then
		float open = max(going, smoothstep(0.75, 0.95, sin(t * 0.31 + phase * 3.0)) * 0.8);
		float out_ = max(0.0, abs(v.x) - 0.04);
		v.y += (0.25 + 0.55 * sin(t * 15.0 + phase)) * out_ * 1.6 * open;
		v.x += sign(v.x) * out_ * 1.5 * open;
	}
	// the body rocks with the hop, the back rises and falls (a seal goes like this), at rest it bows to the ground
	v.y += going * 0.10 * sin(x * 3.14159 * 8.0 - v.z * 3.0) * clamp(abs(v.z) * 1.6, 0.0, 1.0);
	float bow = smoothstep(0.35, 0.8, sin(t * 0.37 + phase * 5.0)) * still * (0.8 + 0.2 * sin(t * 6.0 + phase));
	joint(v, n, vec3(0.0, 0.05, 0.0), -0.34 * bow * smoothstep(0.10, 0.45, v.y));
	v.y += hop * 0.13;
	float side_ = fract(id * 7.0) > 0.5 ? 1.0 : -1.0;
	float turn = gone / 1.1 + phase;
	turn_y(v, n, vec2(0.0), -turn * side_);
	v.xz += 1.1 * vec2(cos(turn), side_ * sin(turn)) * -side_;
}
