shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/fauna_move.gdshaderinc"
#include "res://shaders/matter.gdshaderinc"
// Wild herds (scripts/battle/fauna.gd), painted with vertex colours and never quite still.
varying vec3 col;
varying vec3 rest_p;
varying vec3 rest_n;
varying flat float stuff;

void vertex() {
	col = COLOR.rgb;
	stuff = matter_of(COLOR.a);
	rest_p = VERTEX;
	rest_n = NORMAL;
	vec3 root = MODEL_MATRIX[3].xyz;
	// no two of a herd wear quite the same coat
	float id = fract(sin(dot(root.xz, vec2(39.3, 11.7))) * 43758.5453);
	col *= mix(vec3(0.84, 0.82, 0.80), vec3(1.12, 1.10, 1.06), id);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	fauna_move(v, n, UV, UV2, root, TIME);
	VERTEX = v;
	NORMAL = n;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	AIR_VERTEX(wp);
}

void fragment() {
	float mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
	vec3 c = matter_paint(col, stuff, rest_p, normalize(rest_n), mirror, -VERTEX.z, 0.0);
	ALBEDO = c;
	EMISSION = c * 0.05;
	AIR_FRAGMENT;
}
