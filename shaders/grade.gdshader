shader_type canvas_item;
// The final touch on the 3D picture.
//  - the paint finish (`paint` > 0): a small Kuwahara-style pass that rounds the frame into strokes,
//    as on a painted film background. Each pixel takes the mean of the calmest of the four corners
//    around it (blended by how calm each one is), so flat areas melt into brush marks and edges stay
//    sharp. Busy spots (platoons, banners) and the ink lines of the figures are kept as they are, so
//    the troops stay readable. 1 = light (3x3 taps between pixels, for phones), 2 = full (5x5).
//  - a soft bloom around bright things, a gentle warm-light / cool-shade grade, a faint vignette.
uniform float bloom = 0.26;
uniform float vignette = 0.12;
uniform int paint = 0;

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.55, 0.15));
}

// takes the colour already sampled: handing TEXTURE itself to a function is an engine error
vec3 bright(vec3 c) {
	float l = luma(c);
	return c * smoothstep(0.8, 1.05, l);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 src = texture(TEXTURE, UV).rgb;
	vec3 c = src;
	if (paint > 0) {
		int n = paint > 1 ? 2 : 1;
		float step_px = paint > 1 ? 1.0 : 1.5;
		vec3 sum0 = vec3(0.0); vec3 sum1 = vec3(0.0); vec3 sum2 = vec3(0.0); vec3 sum3 = vec3(0.0);
		float sq0 = 0.0; float sq1 = 0.0; float sq2 = 0.0; float sq3 = 0.0;
		float ls0 = 0.0; float ls1 = 0.0; float ls2 = 0.0; float ls3 = 0.0;
		for (int j = -n; j <= n; j++) {
			for (int i = -n; i <= n; i++) {
				vec3 t = textureLod(TEXTURE, UV + vec2(float(i), float(j)) * px * step_px, 0.0).rgb;
				float l = luma(t);
				float l2 = l * l;
				if (i <= 0 && j <= 0) { sum0 += t; ls0 += l; sq0 += l2; }
				if (i >= 0 && j <= 0) { sum1 += t; ls1 += l; sq1 += l2; }
				if (i <= 0 && j >= 0) { sum2 += t; ls2 += l; sq2 += l2; }
				if (i >= 0 && j >= 0) { sum3 += t; ls3 += l; sq3 += l2; }
			}
		}
		float k = 1.0 / float((n + 1) * (n + 1));
		float v0 = max(sq0 * k - ls0 * ls0 * k * k, 0.0);
		float v1 = max(sq1 * k - ls1 * ls1 * k * k, 0.0);
		float v2 = max(sq2 * k - ls2 * ls2 * k * k, 0.0);
		float v3 = max(sq3 * k - ls3 * ls3 * k * k, 0.0);
		// the calmer a corner, the more it counts (a hard choice would leave square blocks)
		float w0 = 1.0 / pow(1.0 + v0 * 2500.0, 2.0);
		float w1 = 1.0 / pow(1.0 + v1 * 2500.0, 2.0);
		float w2 = 1.0 / pow(1.0 + v2 * 2500.0, 2.0);
		float w3 = 1.0 / pow(1.0 + v3 * 2500.0, 2.0);
		vec3 painted = (sum0 * w0 + sum1 * w1 + sum2 * w2 + sum3 * w3) * k / (w0 + w1 + w2 + w3);
		// keep what must stay crisp: busy detail (troops, flags) and the dark ink of the figures
		float calm = min(min(v0, v1), min(v2, v3));
		float keep = smoothstep(0.004, 0.016, calm);
		float ls = luma(src);
		keep = max(keep, smoothstep(0.16, 0.09, ls) * smoothstep(0.05, 0.12, luma(painted) - ls));
		c = mix(painted, src, keep);
	}
	if (bloom > 0.0) {
		vec3 b = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472;
			vec2 d = vec2(cos(a), sin(a)) * px;
			b += bright(textureLod(TEXTURE, UV + d * 3.5, 0.0).rgb) * 0.65;
			b += bright(textureLod(TEXTURE, UV + vec2(d.x * 0.866 - d.y * 0.5, d.x * 0.5 + d.y * 0.866) * 9.0, 0.0).rgb) * 0.35;
		}
		b /= 6.0;
		c = 1.0 - (1.0 - c) * (1.0 - b * bloom);
	}
	// no pigment is pure: the more a colour screams the more it is mixed back, and a green that
	// is only green takes a little of the earth and of the sky
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float raw = hi - lo;
	c = mix(c, vec3(luma(c)), smoothstep(0.42, 0.95, raw) * 0.34);
	float leaf = max(0.0, c.g - max(c.r, c.b));
	c += vec3(0.10, -0.20, 0.16) * leaf;
	float l = luma(c);
	c = mix(vec3(l), c, 1.04);
	c *= mix(vec3(0.97, 1.0, 1.05), vec3(1.03, 1.01, 0.97), smoothstep(0.25, 0.75, l));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.18);
	float v = length((UV - 0.5) * vec2(1.0, 0.85));
	c *= 1.0 - vignette * smoothstep(0.45, 0.9, v);
	COLOR = vec4(c, 1.0);
}
