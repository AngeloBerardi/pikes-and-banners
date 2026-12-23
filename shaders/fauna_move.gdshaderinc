// How the beasts live (shared by the body and its ink outline). Those of the pack (UV.x < -0.5)
// stroll along a small ring, stop, lower their heads to graze and look about; the horse of the game
// (rig in UV2, no pivots) does the same with its own joints; the small ones built in code stir where
// they stand (UV.y = 1 on the legs, UV.x = 0.5 on neck and head, UV.x = 1 on wings).
#include "res://shaders/soldier_anim.gdshaderinc"
const float RING = 1.15;

void fauna_move(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, vec3 root, float t) {
	float id = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float phase = id * PI2;
	bool pack = uv.x < -0.5;
	bool horse = !pack && rig.x > 0.5 && rig.x < 8.0 && uv.x < 0.4;
	if (pack || horse) {
		// how far it has gone round: the pace swells and dies away, and it halts to feed
		float a = 0.20 + 0.06 * id;
		float beat = 1.6 * a * t + phase * 3.0;
		float pace = 0.5 + 0.5 * cos(beat);
		float turn = a * t + sin(beat) / 1.6 + phase;
		float hip = pack ? clamp(-uv.y, 0.3, 1.6) : 1.15;
		float feed = smoothstep(0.16, 0.02, pace);
		float steps = turn * RING / (hip * 1.1);
		if (pack) {
			float low = clamp((-uv.y - 0.30) * 0.95, 0.20, 1.02);
			low = -uv.y > 1.9 ? 0.12 : low;
			vec3 rest = v;
			vec3 rn = n;
			beast_anim(v, n, uv, rig, 1.0, fract(steps), low * feed, t, id, 1.0);
			// the slower it goes, the shorter the stride
			float limb = floor(rig.x + 0.001);
			if (limb < 4.5) {
				float k = smoothstep(0.0, 0.35, pace);
				v = mix(rest, v, k);
				n = normalize(mix(rn, n, k));
			}
		} else {
			soldier_anim(v, n, uv, rig, vec4(id, pace > 0.12 ? 0.4 : 0.0, 0.0, 0.0), t);
		}
		float side = fract(id * 7.0) > 0.5 ? 1.0 : -1.0;
		turn_y(v, n, vec2(0.0), -turn * side);
		v.xz += RING * vec2(cos(turn), side * sin(turn)) * -side;
		return;
	}
	if (uv.x > 1.5) {
		// a peasant at his work: he swings the hoe, stops to breathe, turns to the next clod
		float beat = t * (0.26 + 0.05 * id) + phase;
		float rest = step(0.72, fract(beat * 0.21 + id));
		soldier_anim(v, n, uv, rig, vec4(id, 0.0, rest > 0.5 ? 0.0 : clamp(fract(beat), 0.002, 0.99), 0.0), t);
		turn_y(v, n, vec2(0.0), phase + floor(beat * 0.2) * 0.9);
		return;
	}
	float moving = abs(cos(t * 0.23 + phase));
	if (uv.y > 0.5) {
		float side = v.x < 0.0 ? 0.0 : 3.14159;
		float reach = clamp(1.0 - v.y * 1.6, 0.0, 1.0);
		v.z += sin(t * 3.2 + side + phase) * 0.03 * reach * moving;
	}
	if (uv.x > 0.4 && uv.x < 0.6) {
		turn_y(v, n, vec2(0.0, -0.1), 0.5 * sin(t * 0.7 + phase) * smoothstep(0.2, 0.7, sin(t * 0.43 + phase * 2.0)));
	}
	if (uv.x > 0.9) {
		float flap = step(0.4, sin(t * 0.4 + phase));
		v.y += (sin(t * 9.0 + phase) * 0.35 + 0.15) * max(0.0, abs(v.x) - 0.1) * flap;
	}
}
