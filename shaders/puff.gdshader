shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Dust, smoke, sparks and splinters, drawn as painted puffs that always face the eye: a lobed
// cloud with a sunlit crown and a cool belly; what is solid (alpha near 1) is a chip that tumbles.
global uniform vec3 sun_col;
global uniform vec3 shade_col;
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec4 tint;
varying float seed;

void vertex() {
	tint = COLOR;
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float a = seed * 6.2831 + TIME * (tint.a > 0.93 ? 9.0 : 0.35) * (seed - 0.5) * 2.0;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(root, 1.0));
	VERTEX = (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * s;
	UV = VERTEX.xy * 0.0 + (UV - 0.5) * 2.0;
}

void fragment() {
	float r = length(UV);
	if (tint.a > 0.93) {
		// a chip of stone or wood, or a spark
		if (abs(UV.x) * 1.5 + abs(UV.y) > 0.75) { discard; }
		ALBEDO = tint.rgb * tint.rgb * (UV.x > 0.0 ? 0.75 : 1.1);
		ALPHA = 1.0;
	} else {
		float n = texture(noise_tex, UV * 0.11 + vec2(seed * 7.0, seed * 3.0)).r;
		float edge = 0.70 - r + (n - 0.5) * 0.7;
		float lit = smoothstep(-0.15, 0.25, UV.y * 0.6 - UV.x * 0.25 + (n - 0.5) * 1.2);
		vec3 c = tint.rgb * tint.rgb;
		c = mix(c, vec3(dot(c, vec3(0.34))), 0.62) * 1.25;
		ALBEDO = c * mix(shade_col * 1.15, mix(sun_col, vec3(dot(sun_col, vec3(0.34))), 0.5), lit);
		ALPHA = tint.a * 0.72 * smoothstep(0.0, 0.30, edge) * smoothstep(1.0, 0.80, r);
	}
}
