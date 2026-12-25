shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// The ink line around the captain on his stage: soldier_ink.gdshader with his movements.
#include "res://shaders/captain.gdshaderinc"
uniform float width = 0.010;
uniform float px = 0.0007;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);
varying float high;
varying float drawn;      // eyes, lips and brows take no line: drawn at no distance it would lie on them, black

void vertex() {
	vec3 vert = VERTEX;
	vec3 nor = NORMAL;
	captain_move(vert, nor, UV, UV2, TIME);
	float d = length((MODELVIEW_MATRIX * vec4(vert, 1.0)).xyz);
	drawn = UV.y < -0.5 ? 0.0 : 1.0;
	VERTEX = vert + nor * clamp(d * px, width * 0.2, width) * drawn;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (drawn < 0.5 || captain_gone(FRAGCOORD.xy, high)) { discard; }
	ALBEDO = ink;
}
