shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "res://shaders/fauna_move.gdshaderinc"
// The ink outline of a wild beast: the same idle motion as its body, then grown along the normals,
// about as wide on screen near and far (see ink.gdshader).
uniform float width = 0.06;
uniform float px = 0.0024;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

global uniform vec4 curve;

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	fauna_move(v, n, UV, UV2, MODEL_MATRIX[3].xyz, TIME);
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	float d = length((MODELVIEW_MATRIX * vec4(v, 1.0)).xyz);
	VERTEX = v + n * clamp(d * px / sc, width * 0.35, width);
	if (curve.z > 0.0) {
		vec2 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(c, c) * curve.z / max(MODEL_MATRIX[1][1], 0.01);
	}
}

void fragment() {
	ALBEDO = ink;
}
