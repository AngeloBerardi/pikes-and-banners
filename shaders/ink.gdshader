shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Ink outline for figures (inverted hull): grows the mesh along its normals and draws the back faces
// dark. The line keeps about the same width on screen near and far (`px` per unit of distance),
// between a third of `width` and `width` (in the mesh's own units), so it never swallows a figure.
uniform float width = 0.06;
uniform float px = 0.0024;
uniform vec3 ink : source_color = vec3(0.09, 0.06, 0.05);

global uniform vec4 curve;      // the round horizon (see air.gdshaderinc)

void vertex() {
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * clamp(d * px / sc, width * 0.35, width);
	if (curve.z > 0.0) {
		vec2 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - curve.xy;
		VERTEX.y -= dot(c, c) * curve.z / max(MODEL_MATRIX[1][1], 0.01);
	}
	// eyes, lips and brows (UV.y = -1) take no line of their own: with no width it would lie on them, black
	if (UV.y < -0.5) { VERTEX = vec3(0.0); }
}

void fragment() {
	ALBEDO = ink;
}
