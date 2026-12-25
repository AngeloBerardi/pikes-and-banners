// The captain on his stage (scripts/ui/captain_stage.gd): the movements of the soldiers, but one deed
// melts into the next (act_a -> act_b), the head follows what he looks at, and a new dress comes over
// the old one from the top down (cut). act_a and act_b are read as INSTANCE_CUSTOM is for the soldiers.
#include "res://shaders/soldier_anim.gdshaderinc"
uniform vec4 act_a = vec4(0.13, 0.0, 0.0, 0.0);
uniform vec4 act_b = vec4(0.13, 0.0, 0.0, 0.0);
uniform float act_k = 1.0;
uniform vec3 gaze = vec3(0.0);         // turn, nod and tilt of the head
uniform float neck_y = 1.50;
uniform float cut = 0.0;               // height of the border between the old dress and the new
uniform float cut_side = 0.0;          // 1: only what is above it is drawn, -1: only what is below, 0: all
uniform float seen = 1.0;              // less than 1: he is coming or going

void captain_move(inout vec3 v, inout vec3 n, vec2 uv, vec2 rig, float time) {
	vec3 v1 = v;
	vec3 n1 = n;
	vec3 v0 = v;
	vec3 n0 = n;
	soldier_anim(v1, n1, uv, rig, act_b, time, -1.0);
	if (act_k < 0.999) {
		soldier_anim(v0, n0, uv, rig, act_a, time, -1.0);
		v1 = mix(v0, v1, act_k);
		n1 = normalize(mix(n0, n1, act_k) + n1 * 0.001);
	}
	if (uv.x > 1.5) {
		// how much of the point belongs to the head (bone 5) or to the neck (bone 4)
		int pair = int(rig.x + 0.1);
		float w = fract(rig.y + 0.0005);
		int a = pair % 64;
		int b = pair / 64;
		float mine = (a == 5 ? 1.0 : (a == 4 ? 0.45 : 0.0)) * (1.0 - w) + (b == 5 ? 1.0 : (b == 4 ? 0.45 : 0.0)) * w;
		if (mine > 0.001) {
			vec3 pivot = vec3(0.0, neck_y, -0.03);
			vec3 g = gaze * mine;
			joint(v1, n1, pivot, g.y);
			float s = sin(g.z);
			float c = cos(g.z);
			vec2 d = v1.xy - pivot.xy;
			v1.xy = pivot.xy + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
			turn_y(v1, n1, pivot.xz, g.x);
		}
	}
	v = v1;
	n = n1;
}

bool captain_gone(vec2 at, float y) {
	if (cut_side != 0.0 && (y - cut) * cut_side < 0.0) { return true; }
	// a fine screen of points, never a transparency to sort
	return seen < 0.999 && fract(52.9829189 * fract(dot(floor(at), vec2(0.06711056, 0.00583715)))) >= seen;
}
