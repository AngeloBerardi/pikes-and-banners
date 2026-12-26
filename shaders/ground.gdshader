shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define AIR_RIM 0.0
#define AIR_EDGE 0.1
#define AIR_SOFT 0.16
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
// Battlefield ground, painted as a background: flat clean colour in slow tones, thin brush strokes
// that follow the slope, no fine pattern far away; the meadow colours shared with the grass blades,
// warm bare earth, a mossy forest floor, layered cliffs on the steep banks, snow, cultivated plots,
// town streets and the deployment zone. Vertex colour: r = woods, g = height (0..1), b = outside field.
uniform vec4 zone = vec4(0.0);          // x0, z0, x1, z1 (world)
uniform float zone_on = 0.0;
uniform vec3 zone_col : source_color = vec3(1.0, 0.84, 0.36);
uniform vec3 earth : source_color = vec3(0.60, 0.51, 0.38);
uniform vec3 rock : source_color = vec3(0.70, 0.65, 0.55);
uniform float detail = 1.0;
uniform float town_z = -100000.0;       // sieges: streets and yards inside the walls
uniform float town_dir = 1.0;           // 1: the town is at z < town_z, -1: beyond it
uniform vec4 plot_rect[4];              // cultivated plots: centre x, z, half width, half depth
uniform vec4 plot_info[4];              // angle, kind (0 wheat, 1 vines, 2 orchard, 3 ploughed, 4 young), used
varying vec3 wnrm;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR_VERTEX(wp);
}

void fragment() {
	vec3 wpos = air_pos;
	vec2 p = wpos.xz;
	vec4 fine = texture(noise_tex, p * 0.031);
	vec4 mid = texture(noise_tex, p * 0.0093 + vec2(0.2, 0.6));
	vec3 c = meadow_col(p);
	// far ground keeps only its broad, slow tones: no fine pattern to shimmer
	float far = length(wpos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(38.0, 120.0, far);
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	// thin brush strokes that run down the slope of each hill (across the wind on the flat), as a
	// painter lays them. Three fixed directions, mixed by how well each follows the slope: strokes
	// turned point by point would curl into whirlpools
	vec2 down = wnrm.xz;
	float steep = length(down);
	vec2 want = normalize(mix(vec2(0.86, 0.51), down / max(steep, 0.0001), smoothstep(0.03, 0.14, steep)));
	vec3 way = pow(abs(vec3(dot(want, vec2(0.86, 0.51)), dot(want, vec2(-0.0117, 1.0)), dot(want, vec2(-0.8717, 0.49)))), vec3(20.0));
	way /= way.x + way.y + way.z;
	// only the directions that count are read: on the flat, one
	float stroke = 0.0;
	float told = 0.0;
	for (int i = 0; i < 3; i++) {
		if (way[i] < 0.06) { continue; }
		vec2 d = i == 0 ? vec2(0.86, 0.51) : (i == 1 ? vec2(-0.0117, 1.0) : vec2(-0.8717, 0.49));
		vec2 e = vec2(-d.y, d.x);
		vec2 k = vec2(0.032, 0.36);
		stroke += way[i] * textureGrad(noise_tex, vec2(dot(p, d), dot(p, e)) * k + float(i) * 0.33, vec2(dot(px, d), dot(px, e)) * k, vec2(dot(py, d), dot(py, e)) * k).g;
		told += way[i];
	}
	stroke /= max(told, 0.06);
	float paint = smoothstep(0.6, 0.66, stroke) * 0.11 - smoothstep(0.36, 0.3, stroke) * 0.09;
	c *= 1.0 + paint * (0.45 + 0.55 * near);
	// what lies on the ground here: turf, bare earth, the leaves of the wood, cobbles; one painted tile each,
	// read once (the tiles share their measure, so that the borders between them stay clean)
	float bare = mid.r * 0.8 + fine.g * 0.2;
	bool street = (wpos.z - town_z) * town_dir < 0.0;
	float what = P_TURF;
	if (street) { what = mid.r > 0.5 ? P_COBBLES : P_EARTH; }
	else if (bare + (fine.b - 0.5) * 0.10 > 0.735) { what = P_EARTH; }
	else if (COLOR.r + (fine.b - 0.5) * 0.35 > 0.5) { what = P_LITTER; }
	// far away a blade is less than a point of the screen: nothing is read there
	float see = 1.0 - smoothstep(60.0, 115.0, far);
	vec4 m = vec4(0.5);
	if (see > 0.01) {
		vec2 tuv = vec2(dot(p, vec2(0.342, 0.090)), dot(p, vec2(0.090, -0.342)));
		m = mix(m, painted_grad(what, tuv, vec2(dot(px, vec2(0.342, 0.090)), dot(px, vec2(0.090, -0.342))) * 0.7, vec2(dot(py, vec2(0.342, 0.090)), dot(py, vec2(0.090, -0.342))) * 0.7), see);
	}
	float lawn = what == P_TURF ? 1.0 - snow : 0.0;
	// blade by blade: some take the yellow of the sun, some the blue of the shade
	c *= mix(vec3(1.0), (0.34 + 1.32 * m.r) * mix(vec3(0.90, 0.98, 1.06), vec3(1.10, 1.02, 0.86), m.a), lawn * (0.35 + 0.65 * near));
	// and how it leans to the sun
	float lean = clamp((dot(sun_dir.xz, vec2(0.967, 0.254)) * (m.g - 0.5) + dot(sun_dir.xz, vec2(0.254, -0.967)) * (m.b - 0.5)) * 2.0, -0.45, 0.5) * (what == P_TURF ? 0.6 : 1.0);
	// drifts of small flowers and clover seen from above, between the blades
	float bloom_n = texture(noise_tex, p * 0.017 + vec2(0.11, 0.83)).r;
	float dots = smoothstep(0.56, 0.66, bloom_n) * near * (1.0 - snow);
	if (dots > 0.01) { dots *= step(0.80, textureGrad(noise_tex, p * 0.41, px * 0.41, py * 0.41).b); }
	c = mix(c, mix(vec3(0.80, 0.78, 0.62), vec3(0.72, 0.50, 0.10), step(0.5, fine.a)), dots * 0.55);
	// higher ground catches a paler light
	c *= 0.92 + 0.16 * COLOR.g;
	// warm bare earth in worn patches, with pebbles
	float earth_k = max(smoothstep(0.735, 0.80, bare), what == P_EARTH ? 0.72 : 0.0) * (1.0 - snow);
	vec3 e = earth * (0.92 + 0.16 * fine.r * near);
	if (what == P_EARTH) { e *= m.r * 2.0; }
	c = mix(c, mix(c, e, 0.4), smoothstep(0.66, 0.74, bare) * (1.0 - snow));
	c = mix(c, e, earth_k);
	// forest floor: deep moss with fallen leaves
	vec3 litter = mix(lin(vec3(0.30, 0.42, 0.18)), lin(vec3(0.50, 0.42, 0.20)), smoothstep(0.55, 0.75, fine.g));
	if (what == P_LITTER) {
		litter = mix(litter, mix(lin(vec3(0.46, 0.34, 0.18)), lin(vec3(0.66, 0.46, 0.20)), m.a), smoothstep(0.16, 0.24, m.a) * 0.8) * m.r * 2.0;
	}
	c = mix(c, litter, smoothstep(0.2, 0.8, COLOR.r) * 0.75 * (1.0 - snow * 0.6));
	// cliffs: layered stone on the steep banks, a lip of grass above
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float cliff = smoothstep(0.17, 0.25, slope + (fine.r - 0.5) * 0.12);
	if (cliff > 0.01) {
		bool side = abs(wnrm.x) > abs(wnrm.z);
		vec4 rm = painted_grad(P_ROCK, vec2(side ? p.y : p.x, wpos.y) * 0.17, vec2(side ? px.y : px.x, dFdx(wpos.y)) * 0.12, vec2(side ? py.y : py.x, dFdy(wpos.y)) * 0.12);
		c = mix(c, rock * rm.r * 2.0 * mix(vec3(1.08, 1.0, 0.90), vec3(0.90, 0.98, 1.08), rm.a) * (0.84 + 0.32 * rm.a), cliff);
		lean = mix(lean, clamp(((side ? sun_dir.z : sun_dir.x) * (rm.g - 0.5) + sun_dir.y * (rm.b - 0.5)) * 2.0, -0.45, 0.5), cliff);
	}
	// the banks of rock are cut into flat facets, each in one tone of the light
	vec3 facet = normalize(cross(dFdx(wpos), dFdy(wpos)));
	facet *= sign(dot(facet, wnrm) + 0.0001);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(wnrm, facet, cliff * 0.85)), 0.0)).xyz);
	// the relief of what lies there: edges toward the sun take its light
	float relief = 1.0 + 0.95 * lean * (1.0 - snow * 0.7);
	c *= relief;
	// cultivated plots
	for (int i = 0; i < 4; i++) {
		if (plot_info[i].z < 0.5) { continue; }
		vec2 d = p - plot_rect[i].xy;
		float a = -plot_info[i].x;
		vec2 l = vec2(cos(a) * d.x - sin(a) * d.y, sin(a) * d.x + cos(a) * d.y);
		vec2 ed = plot_rect[i].zw - abs(l);
		if (ed.x > 0.0 && ed.y > 0.0) {
			float edge = smoothstep(0.0, 1.2, min(ed.x, ed.y));
			int kd = int(plot_info[i].y + 0.5);
			vec3 soil = lin(vec3(0.62, 0.45, 0.29)) * (0.85 + 0.3 * fine.g);
			vec3 pc;
			if (kd == 0) {
				pc = lin(mix(vec3(0.86, 0.70, 0.28), vec3(0.96, 0.84, 0.40), mid.g)) * (0.9 + 0.12 * sin(l.y * 6.0));
			} else if (kd == 1) {
				pc = mix(soil, grass_a, smoothstep(0.3, 0.45, abs(fract(l.x / 2.4) - 0.5)));
			} else if (kd == 2) {
				pc = mix(grass_b, grass_dry, 0.25) * (0.92 + 0.16 * fine.r);
			} else if (kd == 3) {
				pc = soil * (0.8 + 0.25 * sin(l.x * 7.0 + fine.r * 2.0));
			} else {
				pc = mix(grass_b, soil, 0.25 + 0.25 * step(0.5, fract(l.x * 1.6)));
			}
			c = mix(c, pc, edge * (1.0 - snow * 0.7));
			c = mix(c, soil * 0.9, (1.0 - edge) * 0.5);
		}
	}
	// snow lies on the flats and thins on the slopes
	float sn = snow * smoothstep(0.3, 0.12, slope) * (0.78 + 0.22 * fine.r);
	c = mix(c, lin(vec3(0.93, 0.95, 0.99)) * (0.92 + 0.08 * stroke), clamp(sn, 0.0, 1.0));
	// inside the walls: packed earth and cobbles
	if (street) {
		vec3 cob = lin(vec3(0.84, 0.78, 0.66)) * m.r * 2.0 * mix(vec3(1.06, 1.0, 0.92), vec3(0.90, 0.97, 1.06), m.a);
		c = (what == P_COBBLES ? cob : lin(vec3(0.78, 0.67, 0.48)) * (0.9 + 0.2 * fine.r) * m.r * 2.0) * relief;
	}
	if (zone_on > 0.5 && wpos.x > zone.x && wpos.x < zone.z && wpos.z > zone.y && wpos.z < zone.w) {
		float border = step(min(min(wpos.x - zone.x, zone.z - wpos.x), min(wpos.z - zone.y, zone.w - wpos.z)), 0.8);
		c = mix(c, zone_col, 0.08 + border * 0.65);
	}
	ALBEDO = c;
	AIR_FRAGMENT;
}
