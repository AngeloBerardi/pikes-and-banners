shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.06
#define AIR_SOFT 0.06
#define AIR_RIM 0.6
#include "res://shaders/air.gdshaderinc"
// Soldiers drawn with MultiMesh (instance colour must be white). Vertex colour magenta = team colour,
// cyan = team accent, both already shaded per face (the shade is kept). Skin, cloth and height vary
// from man to man (from the instance phase), so a platoon is not a row of clones.
// The rig is in UV2. Animation in soldier_anim.gdshaderinc.
#include "res://shaders/soldier_anim.gdshaderinc"
#include "res://shaders/soldier_colors.gdshaderinc"
#include "res://shaders/matter.gdshaderinc"
uniform vec3 team0 : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 team1 : source_color = vec3(0.70, 0.18, 0.16);
uniform vec3 accent0 : source_color = vec3(0.92, 0.86, 0.7);
uniform vec3 accent1 : source_color = vec3(0.92, 0.86, 0.7);
varying vec3 col;
varying vec3 rest_p;
varying vec3 rest_n;
varying flat float stuff;
uniform bool steps = false;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float code = floor(c.a + 0.001);       // the fraction is his guard, see soldier_anim.gdshaderinc
	float team = mod(code, 2.0);
	float sel = step(1.5, mod(code, 4.0));
	float foot = steps ? c.r : -1.0;
	if (steps) { c.r = fract(float(INSTANCE_ID) * 0.6180340); }
	float id = c.r;
	vec3 vert = VERTEX;
	vec3 base = COLOR.rgb;
	if (COLOR.a > 0.75) {
		base = model_color(COLOR, id, mix(team0, team1, team), mix(accent0, accent1, team), vert);
	}
	col = mix(base, vec3(1.0, 0.95, 0.75), sel * 0.3);
	vec3 nor = NORMAL;
	rest_p = VERTEX;
	rest_n = NORMAL;
	stuff = matter_of(COLOR.a);
	soldier_anim(vert, nor, UV, UV2, c, TIME, foot);
	NORMAL = nor;
	VERTEX = vert * (0.94 + 0.12 * h1(id + 3.0));
	// a deeper, richer palette than the model's, so figures stand out from the bright meadow
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = max(mix(vec3(lum), col, 1.06), vec3(0.0));
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
	vec3 c = matter_paint(col, stuff, rest_p, normalize(rest_n), mirror, -VERTEX.z, 1.0);
	ALBEDO = c;
	// a touch of their own colour, so men never sink into black in the shade
	EMISSION = c * 0.09;
	AIR_FRAGMENT;
}
