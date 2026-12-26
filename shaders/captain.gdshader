shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.06
#define AIR_SOFT 0.06
#define AIR_RIM 0.6
#include "res://shaders/air.gdshaderinc"
// The captain, or his horse, seen from close and alive: the paint of soldier.gdshader (his colours are
// always final), the warm light of the campfire, the bright border of a dress being put on.
#include "res://shaders/captain.gdshaderinc"
#include "res://shaders/matter.gdshaderinc"
uniform vec3 fire_at = vec3(1.4, 0.7, 0.5);
uniform vec3 fire_col : source_color = vec3(1.0, 0.52, 0.18);
uniform float fire = 0.0;
varying vec3 col;
varying vec3 rest_p;
varying vec3 rest_n;
varying flat float stuff;

void vertex() {
	vec3 vert = VERTEX;
	vec3 nor = NORMAL;
	rest_p = VERTEX;
	rest_n = NORMAL;
	stuff = matter_of(COLOR.a);
	captain_move(vert, nor, UV, UV2, TIME);
	NORMAL = nor;
	VERTEX = vert;
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	col = max(mix(vec3(lum), COLOR.rgb, 0.93), vec3(0.0));
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	if (captain_gone(FRAGCOORD.xy, air_pos.y)) { discard; }
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
	vec3 c = matter_paint(col, stuff, rest_p, normalize(rest_n), mirror, -VERTEX.z, 0.0);
	ALBEDO = c;
	// the fire paints its own side of him, in one clean tone like the sun
	vec3 to = fire_at - air_pos;
	float d = length(to);
	float lap = smoothstep(0.02, 0.22, dot(wn, to / d)) / (1.0 + d * d * 0.35);
	EMISSION = c * 0.09 + (c * 0.9 + 0.04) * fire_col * lap * fire;
	if (cut_side != 0.0) {
		EMISSION += vec3(1.0, 0.72, 0.30) * smoothstep(0.045, 0.0, abs(air_pos.y - cut)) * 0.9;
	}
	AIR_FRAGMENT;
}
