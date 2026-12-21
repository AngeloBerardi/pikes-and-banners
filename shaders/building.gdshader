shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define AIR_RIM 0.22
#include "res://shaders/air.gdshaderinc"
// Buildings made by Arch: the detail is drawn here, not modelled. Vertex colour = base colour,
// UV.x = surface kind, CUSTOM0 = (u, v, width, height) in units on the face (v up, from the bottom).
// Kinds: 0 plain, 1 dressed stone, 2 roof tiles, 3 plaster with windows, 4 wooden planks, 5 brick,
// 6 rubble stone, 7 straw, 8 dark opening, 9 plaster without windows, 10 cobbles, 11 half-timbered
// plaster with windows, 12 a lamp or a lit window.
#include "res://shaders/noise.gdshaderinc"
uniform float detail = 1.0;
uniform vec3 shutter : source_color = vec3(0.28, 0.36, 0.24);
global uniform float night;
varying vec3 col;
varying vec4 face;
varying float kind;
varying float vdist;
varying vec3 lpos;

void vertex() {
	col = COLOR.rgb;
	face = CUSTOM0;
	kind = UV.x;
	lpos = VERTEX;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

float line(float x, float w) { return 1.0 - smoothstep(0.0, w, min(x, 1.0 - x)); }

void fragment() {
	vec3 c = col;
	float near = clamp(1.0 - vdist / 220.0, 0.0, 1.0) * detail;
	vec2 uv = face.xy;
	int k = int(kind + 0.5);
	float glow = 0.0;
	float dusk = smoothstep(0.02, 0.4, night);
	bool walled = k == 1 || k == 3 || k == 5 || k == 6 || k == 9 || k == 11;
	if (near > 0.01) {
		if (k == 1 || k == 5) {
			// stone blocks or bricks in courses, alternate joints: each block has its own tone, a
			// sunlit upper edge and a shaded foot, some are chipped or left rough
			vec2 sz = k == 1 ? vec2(0.62, 0.3) : vec2(0.24, 0.09);
			float row = floor(uv.y / sz.y);
			vec2 g = vec2(uv.x / sz.x + mod(row, 2.0) * 0.5 + n_hash(vec2(row, 3.0)) * 0.22, uv.y / sz.y);
			vec2 id = floor(g);
			vec2 f = fract(g);
			float h1 = n_hash(id);
			float h2 = n_hash(id + 17.0);
			float mortar = max(line(f.x, 0.05), line(f.y, 0.09));
			vec3 stone = c * (0.84 + 0.28 * h1) * mix(vec3(1.05, 1.0, 0.92), vec3(0.93, 0.98, 1.06), h2);
			stone *= 1.0 + near * (smoothstep(0.72, 0.86, f.y) * 0.12 - smoothstep(0.30, 0.12, f.y) * 0.14 - smoothstep(0.26, 0.08, f.x) * 0.06);
			stone *= 0.94 + 0.12 * vnoise(uv * 6.0 + h1 * 40.0);
			c = mix(stone, c * 0.66, mortar * near);
			// broad stains and a little green in the old courses
			c *= 0.88 + 0.22 * vnoise(uv * 0.35);
			c = mix(c, vec3(0.42, 0.50, 0.22), smoothstep(0.64, 0.82, vnoise(uv * vec2(0.5, 0.9) + 7.0)) * smoothstep(3.0, 0.4, lpos.y) * 0.6);
		} else if (k == 2) {
			// curved terracotta tiles in columns, a shadow under each course, a little moss
			float colw = 0.2;
			float cu = fract(uv.x / colw);
			float course = fract(uv.y / 0.32);
			// the round lip of each tile bites into the course below
			float lip = 0.16 * (1.0 - pow(abs(cu * 2.0 - 1.0), 2.0));
			float row = floor(uv.y / 0.32 + lip);
			course = fract(uv.y / 0.32 + lip);
			float shade = 0.66 + 0.42 * sin(cu * 3.1416);
			shade *= mix(0.62, 1.0, smoothstep(0.0, 0.16, course)) * mix(1.0, 1.10, smoothstep(0.7, 0.95, course));
			float tile = n_hash(vec2(floor(uv.x / colw), row));
			vec3 clay = mix(vec3(0.90, 0.88, 0.88), vec3(1.20, 1.10, 0.96), tile);
			clay = tile > 0.93 ? vec3(0.62, 0.60, 0.62) : clay;
			c *= mix(vec3(1.0), shade * clay, near);
			c = mix(c, vec3(0.32, 0.36, 0.2), smoothstep(0.62, 0.8, vnoise(uv * 0.9)) * 0.35 * near);
		} else if (k == 3 || k == 9 || k == 11) {
			// limewash: a few broad tones, rain stains running down from the eaves, damp rising
			// from the ground, a darker plinth, and rows of windows with shutters and sills
			c *= 0.95 + 0.08 * smoothstep(0.35, 0.65, vnoise(uv * 0.9));
			float streak = smoothstep(0.58, 0.72, vnoise(vec2(uv.x * 2.2, uv.y * 0.18 + 3.0)));
			float from_top = smoothstep(face.w - 2.4, face.w - 0.1, uv.y);
			c = mix(c, c * vec3(0.8, 0.78, 0.72), streak * from_top * 0.7 * near);
			float damp = smoothstep(0.95 + 0.5 * vnoise(vec2(uv.x * 0.8, 1.7)), 0.35, uv.y);
			c = mix(c, c * vec3(0.78, 0.8, 0.7), damp * 0.6 * near);
			c = mix(c, c * vec3(0.7, 0.68, 0.64), step(uv.y, 0.32) * near);
			if (k != 11) {
				// where the render has fallen the bricks show, and dressed stones bind the corners
				float bare = smoothstep(0.73, 0.75, vnoise(uv * vec2(1.1, 1.5) + face.zw * 3.0)) * step(0.55, n_hash(face.zw + 2.0));
				float brow = floor(uv.y / 0.085);
				vec2 bf = fract(vec2(uv.x / 0.22 + mod(brow, 2.0) * 0.5, uv.y / 0.085));
				vec3 brick = vec3(0.60, 0.31, 0.21) * (0.8 + 0.4 * n_hash(vec2(floor(uv.x / 0.22 + mod(brow, 2.0) * 0.5), brow)));
				brick = mix(brick, vec3(0.62, 0.54, 0.44), max(line(bf.x, 0.08), line(bf.y, 0.16)));
				c = mix(c, brick, bare * near);
				float qrow = floor(uv.y / 0.26);
				float reach = 0.13 + 0.09 * mod(qrow, 2.0);
				float qx = min(uv.x, face.z - uv.x);
				float quoin = step(qx, reach) * step(1.2, face.z);
				vec3 qs = vec3(0.70, 0.64, 0.53) * (0.86 + 0.24 * n_hash(vec2(qrow, face.z)));
				qs *= 1.0 - 0.32 * max(line(fract(uv.y / 0.26), 0.1), smoothstep(0.03, 0.0, reach - qx));
				c = mix(c, qs, quoin * near);
			} else {
				// posts, rails and braces of oak
				float bay = max(0.7, face.z / max(1.0, floor(face.z / 0.95 + 0.5)));
				vec2 t = vec2(uv.x / bay, uv.y / 1.15);
				vec2 f = fract(t);
				float beam = step(min(f.x, 1.0 - f.x) * bay, 0.055) + step(min(f.y, 1.0 - f.y) * 1.15, 0.055);
				float lean = n_hash(floor(t) + face.zw) > 0.5 ? f.x : 1.0 - f.x;
				float cross_on = step(0.55, n_hash(floor(t) + 5.0 + face.zw));
				beam += cross_on * step(abs(f.y - lean) * 0.7, 0.05);
				vec3 oak = vec3(0.30, 0.19, 0.115) * (0.85 + 0.3 * vnoise(uv * vec2(5.0, 5.0)));
				c = mix(c, oak, clamp(beam, 0.0, 1.0) * near);
			}
			// a door in the middle of the wide walls of most houses
			float door_on = (k == 11 ? 0.0 : 1.0) * step(2.4, face.z) * step(0.35, n_hash(face.zw + 0.7)) * step(1.9, face.w);
			float dx = abs(uv.x - face.z * 0.5);
			float door = door_on * step(dx, 0.42) * step(uv.y, 1.72);
			if (door > 0.5 && near > 0.01) {
				float frame = step(0.36, dx) + step(1.64, uv.y);
				vec3 wood = vec3(0.36, 0.23, 0.14) * (0.86 + 0.2 * n_hash(vec2(floor(uv.x / 0.21), 3.0)));
				wood *= 1.0 - line(fract(uv.x / 0.21), 0.08) * 0.35;
				c = mix(wood, vec3(0.62, 0.58, 0.52), frame);
			}
			if (k != 9 && door < 0.5) {
				float sp = 0.95;
				float n = max(1.0, floor((face.z - 0.3) / sp));
				float x0 = (face.z - n * sp) * 0.5;
				float wx = (uv.x - x0) / sp;
				float fh = 1.15;
				float fy = (uv.y - 0.55) / fh;
				float storey = floor(fy);
				if (wx > 0.0 && wx < n && fy > 0.0 && uv.y < face.w - 0.45) {
					vec2 cell = vec2(fract(wx), fract(fy));
					// a round head on the windows of the better houses, a stone frame, a cross of lead
					float rounded = step(0.6, n_hash(face.zw + 9.0));
					float head = 0.72 - rounded * pow(abs(cell.x - 0.5) / 0.16, 2.0) * 0.12;
					float win = step(0.34, cell.x) * step(cell.x, 0.66) * step(0.18, cell.y) * step(cell.y, head);
					float rim = step(0.305, cell.x) * step(cell.x, 0.695) * step(0.15, cell.y) * step(cell.y, head + 0.04) * (1.0 - win);
					float bars = max(step(abs(cell.x - 0.5), 0.012), step(abs(cell.y - 0.47), 0.012));
					float inside = step(0.55, n_hash(vec2(floor(wx), storey + 4.0) + face.zw));
					float sh = (step(0.18, cell.x) * step(cell.x, 0.34) + step(0.66, cell.x) * step(cell.x, 0.82)) * step(0.18, cell.y) * step(cell.y, 0.72);
					float sill = step(0.3, cell.x) * step(cell.x, 0.7) * step(0.12, cell.y) * step(cell.y, 0.18);
					float open = step(0.5, n_hash(vec2(floor(wx), storey) + face.zw));
					vec3 glass = mix(vec3(0.08, 0.07, 0.07), vec3(0.18, 0.16, 0.14), cell.y);
					glass = mix(glass, vec3(0.24, 0.32, 0.38), smoothstep(0.1, 0.0, abs(cell.x + cell.y * 0.5 - 0.72)) * 0.7);
					glass = mix(glass, vec3(0.16, 0.12, 0.09), bars);
					c = mix(c, vec3(0.74, 0.68, 0.58), rim * near);
					c = mix(c, glass, win * near);
					glow = win * (1.0 - bars) * inside * dusk;
					vec3 paint_c = mix(shutter, n_hash(face.zw + 1.0) > 0.5 ? vec3(0.42, 0.20, 0.14) : vec3(0.20, 0.30, 0.36), step(0.4, n_hash(face.zw + 4.0)));
					paint_c *= 0.82 + 0.28 * step(0.5, fract(cell.y * 14.0));
					c = mix(c, paint_c * (0.85 + 0.3 * n_hash(face.zw)), sh * open * near);
					// geraniums on some sills
					float pots = step(0.72, n_hash(vec2(floor(wx) + 3.0, storey) + face.zw)) * step(0.32, cell.x) * step(cell.x, 0.68);
					float bush = pots * step(0.17, cell.y) * step(cell.y, 0.24 + 0.07 * vnoise(uv * 26.0));
					c = mix(c, n_hash(floor(uv * 30.0)) > 0.62 ? vec3(0.80, 0.14, 0.12) : vec3(0.18, 0.34, 0.10), bush * near);
					c = mix(c, vec3(0.85, 0.82, 0.76), sill * near);
				}
			}
		} else if (k == 4) {
			float pl = fract(uv.x / 0.22);
			c *= mix(1.0, (0.84 + 0.2 * n_hash(vec2(floor(uv.x / 0.22), 0.0))) * (1.0 - line(pl, 0.06) * 0.4) * (0.94 + 0.06 * vnoise(vec2(uv.x * 3.0, uv.y * 0.4))), near);
		} else if (k == 6) {
			vec2 cl = cells(uv * 2.6);
			c *= mix(1.0, (0.8 + 0.28 * cl.y) * mix(0.66, 1.0, smoothstep(0.05, 0.25, cl.x)), near);
			c = mix(c, vec3(0.28, 0.36, 0.16), smoothstep(0.66, 0.8, vnoise(uv * 0.8 + 3.0)) * 0.5 * near);
		} else if (k == 7) {
			c *= mix(1.0, 0.82 + 0.24 * vnoise(vec2(uv.x * 9.0, uv.y * 1.2)), near);
		} else if (k == 8) {
			c = vec3(0.06, 0.05, 0.05);
		} else if (k == 10) {
			vec2 cl = cells(uv * 3.0);
			c *= mix(1.0, (0.85 + 0.2 * cl.y) * mix(0.6, 1.0, smoothstep(0.05, 0.2, cl.x)), near);
		}
	}
	if (k == 12) {
		glow = 0.35 + 0.65 * dusk;
	}
	if (walled) {
		// ivy that climbs from the ground on some walls, leaf by leaf
		float has = step(0.74, n_hash(face.zw * 1.7 + 11.0));
		float tall = face.w * (0.35 + 0.75 * vnoise(vec2(uv.x * 0.9 + face.z, 2.0))) * smoothstep(0.25, 0.6, vnoise(vec2(uv.x * 0.55 + face.w * 3.0, 8.0)));
		vec2 lf = cells(uv * 9.0);
		float ivy = has * step(uv.y + lf.y * 0.35, tall) * step(0.05, near);
		vec3 leaf = mix(vec3(0.13, 0.26, 0.08), vec3(0.30, 0.44, 0.13), lf.y) * mix(0.55, 1.1, smoothstep(0.02, 0.3, lf.x));
		c = mix(c, leaf, ivy);
		glow *= 1.0 - ivy;
		// the shade under the eaves, and where the wall meets the ground
		c *= 1.0 - 0.26 * smoothstep(0.34, 0.0, face.w - uv.y) * near - 0.22 * smoothstep(0.28, 0.0, uv.y) * near;
	}
	// weathering: darker and mossier low on every wall, warmer at the top
	c *= 0.82 + 0.18 * clamp(lpos.y * 0.3, 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = max(mix(vec3(l), c, 1.06), vec3(0.0));
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.56, 0.20) * glow * 0.85;
	AIR_FRAGMENT;
}
