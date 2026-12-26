// What a figure is made of. Sculpt writes the material of each point in the alpha of its colour
// (steps of 4/255 below 1.0, or below 0.5 for the colours that are final, as the captain's):
// 0 plain (skin, eyes), 1 plate, 2 mail, 3 cloth, 4 leather, 5 wood, 6 hair; a horse's hide is 7, a tiger's 8.
// Rings, folds, grain and the sky mirrored in the steel are drawn on the resting shape (`rp`, `rn`), so they stick
// to the man while he moves, and melt away with distance; the weave of the cloth, the grain of the leather and the
// scratches and smudges of the steel come from the painted surfaces (paint.gdshaderinc), one read each.
#include "res://shaders/paint.gdshaderinc"

float matter_of(float a) {
	if (a > 0.8 && a < 0.9) { return 7.0; }
	float k = a > 0.75 ? 1.0 - a : 0.502 - a;
	return a < 0.35 ? 0.0 : clamp(floor(k * 63.75 + 0.5), 0.0, 8.0);
}

float mt_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float mt_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mt_hash(i), mt_hash(i + vec2(1.0, 0.0)), f.x), mix(mt_hash(i + vec2(0.0, 1.0)), mt_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// `mirror`: the height (-1..1) of the piece of world the plate mirrors toward the eye
vec3 matter_paint(vec3 c, float kind, vec3 rp, vec3 rn, float mirror, float dist, float mud) {
	int k = int(kind + 0.5);
	float near = 1.0 - smoothstep(13.0, 30.0, dist);
	float fine = 1.0 - smoothstep(5.0, 13.0, dist);
	// the face of the body a point lies on, laid flat
	vec3 an = abs(rn);
	vec2 q = an.y > 0.75 ? rp.xz : (an.x > an.z ? rp.zy : rp.xy);
	if (k == 1) {
		// plate: a pale band of sky, a dark horizon, a warm glow of ground; clean steps, as painted
		float sky = smoothstep(0.02, 0.12, mirror);
		float glint = smoothstep(0.62, 0.70, mirror) * (1.0 - smoothstep(0.90, 0.96, mirror));
		float horizon = smoothstep(-0.26, -0.18, mirror) * (1.0 - smoothstep(-0.04, 0.06, mirror));
		c *= mix(vec3(0.80, 0.77, 0.74), vec3(1.05, 1.07, 1.10), sky);
		c *= 1.0 - horizon * 0.40;
		c += vec3(0.30, 0.31, 0.33) * glint * (0.4 + dot(c, vec3(0.34)));
		// used, not new: hammered, scratched, a little rust where nobody polishes
		vec4 m = painted(P_STEEL, q * 1.9);
		c *= mix(1.0, (0.30 + 1.40 * m.r) * (1.0 + 0.7 * (m.b - 0.5)), near);
		c = mix(c, c * vec3(0.92, 0.74, 0.58), (1.0 - m.a) * 0.42 * near);
	} else if (k == 2) {
		// mail: rows of small rings, every other row shifted
		vec2 g = q / vec2(0.030, 0.021);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 f = fract(g) - vec2(0.5, 0.35);
		float ring = smoothstep(0.30, 0.10, abs(length(f * vec2(1.0, 0.8)) - 0.36));
		c *= mix(0.82, 0.66 + 0.40 * ring, fine);
		c *= 0.92 + 0.22 * smoothstep(0.1, 0.5, mirror);
		float rows = 0.9 + 0.12 * step(0.5, fract(q.y / 0.075));
		c *= mix(1.0, rows, near * (1.0 - fine));
	} else if (k == 3) {
		// cloth: long soft folds that open downward, a hint of weave, sun-bleached above
		float fold = sin(q.x * 38.0 + sin(q.y * 7.0 + rp.z * 5.0) * 1.5);
		c *= 1.0 + near * (smoothstep(0.45, 0.75, fold) * 0.09 - smoothstep(-0.45, -0.8, fold) * 0.14);
		vec4 m = painted(P_CLOTH, q * 2.7);
		c *= mix(1.0, 0.10 + 1.80 * m.r, near);
		// sun and rain have been on it: paler on the shoulders, duller below
		c *= 0.94 + 0.10 * smoothstep(0.7, 1.5, rp.y);
	} else if (k == 4) {
		vec4 m = painted(P_LEATHER, q * 3.1);
		c *= mix(1.0, (0.20 + 1.60 * m.r) * (1.0 + 0.8 * (m.b - 0.5)), near);
		c += c * 0.35 * smoothstep(0.5, 0.75, mirror) * near;
	} else if (k == 5) {
		float grain = mt_noise(vec2((rp.x + rp.z) * 95.0, (rp.y + rp.z * 0.6) * 7.0));
		c *= mix(1.0, 0.76 + 0.44 * grain, near);
	} else if (k == 6) {
		float lock = mt_noise(vec2((rp.x + rp.z) * 34.0, rp.y * 13.0));
		c *= mix(1.0, 0.82 + 0.36 * lock, near);
		c *= 0.92 + 0.35 * smoothstep(0.45, 0.8, mirror);
	} else if (k == 8) {
		// the tiger: flames of black that close under the belly and ring the tail
		float bend = sin(rp.y * 11.0 + 1.0) * 0.045 + (mt_noise(rp.zy * 13.0) - 0.5) * 0.07;
		float bar = abs(fract((rp.z + bend) * 6.4 + (rp.x > 0.0 ? 0.0 : 0.37)) - 0.5);
		float thick = 0.17 * smoothstep(-0.85, 0.1, rn.y) * (0.6 + 0.8 * mt_noise(rp.zy * 7.0 + 3.0));
		c = mix(c, vec3(0.045, 0.028, 0.02), smoothstep(thick, thick - 0.05, bar) * smoothstep(0.10, 0.30, c.r - c.b * 0.4));
		c *= mix(1.0, 0.88 + 0.24 * mt_noise(vec2(rp.z * 40.0, rp.y * 90.0)), near);
	} else if (k == 7) {
		// a groomed coat: a sheen along the back, dapples on the barrel, fine hair up close
		c *= 0.92 + 0.30 * smoothstep(0.30, 0.55, mirror);
		c *= mix(1.0, 0.90 + 0.18 * mt_noise(rp.zy * vec2(14.0, 11.0)), near);
		c *= mix(1.0, 0.93 + 0.13 * mt_noise(rp.zy * vec2(28.0, 90.0)), fine);
	}
	// hollows: what faces the ground sees no sky
	c *= mix(0.74, 1.0, smoothstep(-0.95, 0.05, rn.y));
	// the road on boots, hems and hooves
	float dirt = mud * smoothstep(0.42, 0.02, rp.y + (mt_noise(rp.xz * 13.0 + rp.y * 9.0) - 0.5) * 0.22);
	return mix(c, vec3(0.17, 0.115, 0.07), dirt * 0.55);
}
