shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define AIR_EDGE 0.06
#define AIR_SOFT 0.06
#define AIR_RIM 0.6
#include "res://shaders/air.gdshaderinc"
// A single person seen from close (the duel, the crowd): the same colours as the soldiers on the
// field, chosen by uniforms instead of by instance.
#include "res://shaders/soldier_colors.gdshaderinc"
#include "res://shaders/matter.gdshaderinc"
uniform vec3 team : source_color = vec3(0.16, 0.30, 0.80);
uniform vec3 accent : source_color = vec3(0.92, 0.86, 0.7);
uniform float man_id = 0.3;
uniform float flash = 0.0;
varying vec3 col;
varying vec3 rest_p;
varying vec3 rest_n;
varying flat float stuff;

void vertex() {
	vec3 vert = VERTEX;
	rest_p = VERTEX;
	rest_n = NORMAL;
	stuff = matter_of(COLOR.a);
	col = COLOR.rgb;
	if (COLOR.a > 0.75) {
		col = man_color(COLOR.rgb, man_id, team, accent, vert);
	}
	VERTEX = vert;
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = max(mix(vec3(lum), col, 1.06), vec3(0.0));
	AIR_VERTEX((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).y;
	vec3 c = matter_paint(col, stuff, rest_p, normalize(rest_n), mirror, -VERTEX.z, 0.0);
	ALBEDO = mix(c, vec3(1.0, 0.25, 0.15), flash * 0.7);
	EMISSION = c * 0.09 + vec3(0.5, 0.08, 0.04) * flash;
	AIR_FRAGMENT;
}
