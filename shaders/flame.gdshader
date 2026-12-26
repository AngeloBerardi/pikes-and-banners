shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A campfire painted in three flat tones, licking upward; it always faces the eye standing up.
// `glow` = 1: the pool of warm light it throws on the ground instead (a flat quad).
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float glow = 0.0;
uniform float strength = 1.0;

void vertex() {
	if (glow < 0.5) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = root + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * s;
	}
}

void fragment() {
	if (glow > 0.5) {
		float r = length(UV - 0.5) * 2.0;
		ALBEDO = vec3(1.0, 0.42, 0.10);
		ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.6) * 0.42 * strength;
	} else {
		float y = 1.0 - UV.y;
		float x = (UV.x - 0.5) * 2.0;
		float n = texture(noise_tex, vec2(x * 0.09 + 0.2, y * 0.10 - TIME * 0.16)).r - 0.5;
		float n2 = texture(noise_tex, vec2(x * 0.22, y * 0.20 - TIME * 0.33)).g - 0.5;
		x = x * 1.45 + (n * 1.3 + n2 * 0.6) * y;
		float body = (1.0 - y) * (0.35 + 0.65 * smoothstep(0.0, 0.25, y)) * 0.95 + n2 * 0.45 * y;
		float f = body - abs(x);
		if (f < 0.0) { discard; }
		vec3 c = mix(vec3(0.95, 0.20, 0.03), vec3(1.0, 0.50, 0.08), step(0.13, f));
		ALBEDO = mix(c, vec3(1.0, 0.86, 0.42), step(0.34, f));
		ALPHA = 0.94;
	}
}
