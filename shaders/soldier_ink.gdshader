shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Ink outline pass for the soldiers (inverted hull, same animation). As in ink.gdshader, the line
// keeps about the same width on screen, between a third of `width` and `width`.
#include "res://shaders/soldier_anim.gdshaderinc"
uniform float width = 0.020;
uniform float px = 0.0013;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

global uniform vec4 curve;
uniform bool steps = false;

float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5453); }

void vertex() {
	vec3 vert = VERTEX;
	vec3 nor = NORMAL;
	vec4 c = INSTANCE_CUSTOM;
	float foot = steps ? c.r : -1.0;
	if (steps) { c.r = fract(float(INSTANCE_ID) * 0.6180340); }
	soldier_anim(vert, nor, UV, UV2, c, TIME, foot);
	vert *= 0.94 + 0.12 * h1(c.r + 3.0);
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	float d = length((MODELVIEW_MATRIX * vec4(vert, 1.0)).xyz);
	VERTEX = vert + nor * clamp(d * px / sc, width * 0.35, width);
	if (curve.z > 0.0) {
		vec2 far = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(far, far) * curve.z / max(MODEL_MATRIX[1][1], 0.01);
	}
	// eyes, lips and brows (UV.y = -1) take no line of their own: with no width it would lie on them, black
	if (UV.y < -0.5) { VERTEX = vec3(0.0); }
}

void fragment() {
	ALBEDO = ink;
}
