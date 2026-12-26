shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.04
#define AIR_SOFT 0.16
#define AIR_RIM 0.22
#define AIR_TRANS 0.24
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
// Trees, bushes, crops and stones drawn with MultiMesh. Crowns are made of leaf cards that always
// face the camera, lit with the rounded normal of the whole crown, so a tree reads as a few soft
// masses of leaves.
// Vertex colour = base colour. UV.x = occlusion inside the crown (0 = not foliage), UV.y = sway.
// CUSTOM0 (cards): xy = corner (-1..1), z = half size (0 = solid geometry), w = atlas cell.
// INSTANCE_CUSTOM: r = turning yellow, g = brightness, b = phase.
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform float sway_k = 1.0;
// campaign map: xyz = the company, w = radius of the clearing around it (0 = off)
global uniform vec4 focus;
global uniform sampler2D presence_tex : filter_linear, repeat_disable;
global uniform vec4 presence_rect;
// battle: xyz = what the camera looks at, w = width of the clear line of sight (0 = off)
global uniform vec4 sight;
uniform float clears = 0.0;   // 1: this planting makes room for troops and for the eye
uniform vec3 autumn : source_color = vec3(0.90, 0.62, 0.20);
uniform float dryness = 0.0;
uniform float snow = 0.0;
varying vec3 col;
varying vec3 card_uv;   // atlas uv, 1 if a card
varying float ao;
varying vec3 rest_p;
varying float woody;

void vertex() {
	vec3 c = COLOR.rgb;
	vec4 ic = INSTANCE_CUSTOM;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	float green = clamp((c.g - max(c.r, c.b)) * 7.0, 0.0, 1.0);
	vec3 tinted = c * (0.82 + ic.g * 0.4);
	tinted = mix(tinted, autumn * (lum * 1.9 + 0.1), green * clamp(ic.r * 0.5 + dryness, 0.0, 1.0));
	col = mix(c, tinted, max(green, 0.3));
	ao = UV.x;
	rest_p = VERTEX;
	woody = step(0.001, UV.y);
	mat3 m = mat3(MODEL_MATRIX);
	float sc = max(length(m[0]), 0.001);
	// a tree standing on a platoon, or right in the line of sight, draws itself into the ground
	float keep = 1.0;
	if (clears > 0.5) {
		vec3 root = MODEL_MATRIX[3].xyz;
		if (presence_rect.z > 0.0) {
			float pr = textureLod(presence_tex, (root.xz - presence_rect.xy) * presence_rect.zw, 0.0).r;
			keep -= smoothstep(0.06, 0.34, pr);
		}
		// campaign map: a clearing travels with the company
		if (focus.w > 0.0) {
			keep = min(keep, smoothstep(focus.w * 0.75, focus.w * 1.25, length(root.xz - focus.xz)));
		}
		if (sight.w > 0.0 && PROJECTION_MATRIX[3][3] == 0.0) {
			vec3 eye = INV_VIEW_MATRIX[3].xyz;
			vec2 to = sight.xz - eye.xz;
			float along = clamp(dot(root.xz - eye.xz, to) / max(dot(to, to), 0.01), 0.0, 1.05);
			float off = length(root.xz - eye.xz - to * along);
			float ray = mix(eye.y, sight.y, along);
			float block = (1.0 - smoothstep(sight.w * 0.7, sight.w * 1.25, off)) * smoothstep(ray - 3.0, ray + 1.0, root.y + 8.0 * sc);
			block = max(block, 1.0 - smoothstep(8.0, 15.0, length(root - eye)));
			keep = min(keep, 1.0 - block);
		}
		keep = clamp(keep, 0.0, 1.0);
	}
	VERTEX *= keep;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.2 + ic.b * 6.2831 + wp.x * 0.05;
	float gust = textureLod(noise_tex, wp.xz * 0.012 - wind.xy * TIME * 0.075, 0.0).r;
	float sway = UV.y * UV.y * sway_k * wind.z * (0.6 + gust);
	vec3 move = vec3(wind.x, 0.0, wind.y) * (sin(t) * 0.5 + 0.6) * 0.16 * sway;
	card_uv = vec3(0.0);
	if (CUSTOM0.z > 0.0) {
		float cell = CUSTOM0.w;
		card_uv = vec3((CUSTOM0.xy * vec2(0.5, -0.5) + 0.5 + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5, 1.0);
		// leaves flutter: each card rocks a little on its own
		float ang = sin(t * 2.3 + VERTEX.x * 3.1 + VERTEX.z * 2.7) * 0.11 * (0.4 + gust) * step(0.001, UV.y)
			+ sin(VERTEX.x * 12.9 + VERTEX.y * 7.7 + VERTEX.z * 5.3) * 0.38;
		vec2 q = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * CUSTOM0.xy;
		vec3 off = (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * CUSTOM0.z * sc * keep;
		move += off;
		wp += off;
	}
	VERTEX += transpose(m) * move / (sc * sc);
	AIR_VERTEX(wp);
}

float dither(vec2 f) { return fract(52.9829189 * fract(dot(floor(f), vec2(0.06711056, 0.00583715)))); }

void fragment() {
	// leaves keep the rounded normal of their crown from either side (the engine turns back faces)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = col;
	if (ao > 0.01) {
		if (card_uv.z > 0.5) {
			vec4 tex = texture(leaves, card_uv.xy);
			if (tex.a < 0.45) {
				discard;
			}
			// a painted crown: the leaf shape gives the edge, not a speckle inside
			c *= 0.78 + tex.r * 0.3;
		}
		// rounded masses of leaves in a few flat tones: a deep cool heart, the body of the crown,
		// and a warm light cap on top
		float tone = smoothstep(0.30, 0.38, ao) * 0.55 + smoothstep(0.70, 0.78, ao) * 0.45;
		c *= mix(0.58, 1.1, tone);
		c = mix(c, c * vec3(1.18, 1.1, 0.74), smoothstep(0.74, 0.82, ao) * 0.55);
		c = mix(c, c * vec3(0.76, 0.94, 1.22), (1.0 - smoothstep(0.30, 0.38, ao)) * 0.6);
		c = mix(c, vec3(0.8, 0.86, 0.94), snow * smoothstep(0.55, 0.95, ao));
		// never in the way: leaves right before the lens thin out
		if (PROJECTION_MATRIX[3][3] == 0.0) {
			if (smoothstep(4.0, 11.0, -VERTEX.z) < dither(FRAGCOORD.xy)) {
				discard;
			}
		}
	} else {
		float close = 1.0 - smoothstep(18.0, 46.0, -VERTEX.z);
		float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
		if (woody > 0.5) {
			// bark: long furrows; on the birch, dark scars across a pale skin
			float around = atan(rest_p.x, rest_p.z);
			float pale = smoothstep(0.42, 0.60, min(col.r, min(col.g, col.b)));
			vec2 dy = vec2(dFdx(rest_p.y), dFdy(rest_p.y)) * 0.62;
			vec2 da = vec2(dFdx(rest_p.x) * rest_p.z - dFdx(rest_p.z) * rest_p.x, dFdy(rest_p.x) * rest_p.z - dFdy(rest_p.z) * rest_p.x) / max(dot(rest_p.xz, rest_p.xz), 0.0004) * 0.3183;      // no seam at the back
			vec4 bk = painted_grad(P_BARK, vec2(around * 0.3183, rest_p.y * 0.62), vec2(da.x, dy.x) * 0.7, vec2(da.y, dy.y) * 0.7);
			float scar = smoothstep(0.62, 0.70, texture(noise_tex, vec2(around * 0.06, rest_p.y * 0.42)).b);
			c *= mix(1.0, mix(bk.r * 2.0 * (0.86 + 0.28 * bk.a), 1.0 - 0.72 * scar, pale), close);
			vec3 tilt = paint_tilt(bk, NORMAL, vec2(da.x, dy.x), vec2(da.y, dy.y), dFdx(VERTEX), dFdy(VERTEX)) * (1.0 - pale) * close;
			c *= 1.0 + 1.1 * paint_light(tilt, (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
			c = mix(c, vec3(0.16, 0.24, 0.05) * (0.4 + 1.2 * bk.r), smoothstep(1.1, 0.0, rest_p.y) * smoothstep(0.40, 0.58, bk.r) * 0.6 * close);
		} else {
			// stone: slabs and cracks, patches of lichen, a darker foot, a pale worn crown
			vec3 an = abs(rest_p);
			vec2 suv = (up > 0.7 ? rest_p.xz : vec2(rest_p.x + rest_p.z, rest_p.y)) * 0.55;
			vec2 sdx = dFdx(suv);
			vec2 sdy = dFdy(suv);
			vec4 rk = painted_grad(P_ROCK, suv, sdx * 0.7, sdy * 0.7);
			float lich = smoothstep(0.60, 0.66, texture(noise_tex, rest_p.zx * 0.37 + rest_p.y * 0.21 + 0.4).g);
			c *= mix(1.0, rk.r * 2.0 * (0.88 + 0.24 * rk.a), close);
			c *= 1.0 + 0.9 * close * paint_light(paint_tilt(rk, NORMAL, sdx, sdy, dFdx(VERTEX), dFdy(VERTEX)), (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
			c = mix(c, vec3(0.42, 0.40, 0.20), lich * 0.45 * close * (0.3 + 0.7 * up));
			c *= 0.88 + 0.22 * up;
		}
		c = mix(c, vec3(0.8, 0.86, 0.94), snow * 0.5 * clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0));
	}
	ALBEDO = c;
	AIR_FRAGMENT;
}
