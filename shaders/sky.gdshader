shader_type sky;
// The painted sky: a clean gradient, a soft sun, billowing clouds lit from the sun's side, and far
// ranges of mountains fading into the haze all around the horizon (with one great twin peak that
// helps to find the way). Everything is drawn here: no geometry.
global uniform vec3 sky_top;
global uniform vec3 sky_low;
global uniform vec3 cloud_lit;
global uniform vec3 cloud_dim;
global uniform float cloud_cover;
global uniform vec3 fog_col;
global uniform vec3 glow_col;
global uniform vec3 sun_dir;
global uniform vec3 shade_col;
global uniform vec4 wind;
global uniform float night;
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float ring(vec2 dir, float scale, float shift) {
	return textureLod(noise_tex, dir * scale + vec2(shift, shift * 0.7), 0.0).r;
}

float far_h(vec2 dir) {
	return pow(ring(dir, 0.55, 0.13), 2.0) * 0.14 + ring(dir, 2.3, 0.4) * 0.018;
}

float mid_h(vec2 dir) {
	return pow(ring(dir, 0.8, 0.57), 2.0) * 0.092 + ring(dir, 3.7, 0.2) * 0.012;
}

vec2 turn(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

// which flank of a painted range a point lies on: compare the ridge a little to its left and to its
// right, farther apart the deeper the point is below the crest, so the faces fan out under each peak
// like the planes of a mountain painted from a height map. 1 = facing the sun, 0 = in shade.
float flank(vec2 dir, float depth, float sun_lr, bool far_range) {
	float a = 0.012 + depth * 1.9;
	float l = far_range ? far_h(turn(dir, -a)) : mid_h(turn(dir, -a));
	float r = far_range ? far_h(turn(dir, a)) : mid_h(turn(dir, a));
	return smoothstep(-0.002, 0.002, (l - r) * sign(sun_lr + 0.0001));
}

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	float s = max(dot(d, sun_dir), 0.0);
	vec3 c = mix(sky_low, sky_top, pow(clamp(y * 1.9, 0.0, 1.0), 0.62));
	// the warm glow around the sun
	c = mix(c, glow_col, pow(s, 6.0) * 0.55 * (1.0 - clamp(y * 1.4, 0.0, 1.0)) + pow(s, 40.0) * 0.35);
	c += vec3(1.0, 0.93, 0.75) * (smoothstep(0.9993, 0.9996, s) * 1.4 + pow(s, 600.0) * 0.5);
	if (night > 0.01 && y > 0.0) {
		vec2 suv = d.xz / (y + 0.4) * 2.2;
		float st = textureLod(noise_tex, suv, 0.0).b;
		c += vec3(0.8, 0.86, 1.0) * smoothstep(0.86, 0.95, st) * night * clamp(y * 3.0, 0.0, 1.0);
	}
	// clouds on a dome: tall heaps near the horizon, scattered puffs above. Painted as on a film
	// background: a clean edge, a white sunlit top, a cool shade and a warm underside
	if (y > -0.02) {
		vec2 uv = d.xz / (max(y, 0.0) + 0.16) * 0.16 + wind.xy * TIME * 0.0016;
		float n = texture(noise_tex, uv).r * 0.66 + texture(noise_tex, uv * 2.7 + 0.31).g * 0.26
			+ texture(noise_tex, uv * 7.1 + 0.63).b * 0.08;
		float lo = 1.0 - cloud_cover;
		float body = smoothstep(lo, lo + 0.045, n);
		// lit from above and from the sun: compare with the density a step toward the sun
		vec2 toward = normalize(sun_dir.xz + vec2(0.001)) * 0.018;
		float n2 = texture(noise_tex, uv + toward).r * 0.66 + texture(noise_tex, (uv + toward) * 2.7 + 0.31).g * 0.26;
		float shade_k = smoothstep(0.0, 0.04, n2 - n * 0.92);
		// the underside: thick cloud above this point (toward the zenith), thin below it
		vec2 up = -normalize(d.xz + vec2(0.0001)) * 0.03;
		float n_up = texture(noise_tex, uv + up).r * 0.66 + texture(noise_tex, (uv + up) * 2.7 + 0.31).g * 0.26;
		float under = smoothstep(0.02, 0.09, n_up - n) * (1.0 - night);
		// the top catches the sun: whiter, where the density falls toward the zenith
		float top_k = smoothstep(0.02, 0.08, n - n_up);
		vec3 cc = mix(cloud_lit, cloud_dim, shade_k * 0.85);
		cc = mix(cc, mix(cloud_lit, vec3(1.0), 0.5), top_k * (1.0 - shade_k) * 0.6 * (1.0 - night));
		vec3 warm = mix(glow_col, vec3(1.0, 0.78, 0.62), 0.45) * mix(cloud_dim, cloud_lit, 0.6) * 1.15;
		cc = mix(cc, warm, under * 0.55);
		cc += glow_col * pow(s, 5.0) * (1.0 - body * 0.6) * 0.45;
		c = mix(c, cc, body * clamp(y * 14.0 + 0.2, 0.0, 1.0));
	}
	// far mountains: three ranges, the farthest the palest
	vec2 dir = normalize(d.xz + vec2(0.0001));
	float a = atan(dir.x, dir.y);
	float peak = exp(-pow((a - 2.55) * 7.0, 2.0)) * 0.17 + exp(-pow((a - 2.82) * 10.0, 2.0)) * 0.12;
	float h3 = 0.014 + pow(ring(dir, 0.55, 0.13), 2.0) * 0.14 + ring(dir, 2.3, 0.4) * 0.018 + peak;
	float h2 = 0.004 + pow(ring(dir, 0.8, 0.57), 2.0) * 0.092 + ring(dir, 3.7, 0.2) * 0.012;
	float h1 = -0.006 + ring(dir, 1.5, 0.81) * 0.05 + ring(dir, 6.0, 0.6) * 0.007;
	vec3 rock = mix(fog_col, shade_col * 0.55, 0.62);
	float sunside = clamp(dot(dir, normalize(sun_dir.xz + vec2(0.001))), -1.0, 1.0);
	// far mountains painted from a height map: each flank lit or shaded by which way it faces
	float sun_lr = dot(vec2(-dir.y, dir.x), normalize(sun_dir.xz + vec2(0.001)));   // the side turn(dir, +a) looks at
	vec3 flank_lit = mix(fog_col, glow_col, 0.35) * 1.06;
	if (y < h3) {
		vec3 m = mix(rock, fog_col, 0.62);
		m = mix(m, mix(m, flank_lit, 0.55), flank(dir, h3 - y, sun_lr, true) * (1.0 - night));
		// snow lies above one height for the whole range, in tongues that run down the gullies
		float patchy = textureLod(noise_tex, vec2(a * 0.55, y * 1.7), 0.0).r * 0.7 + textureLod(noise_tex, vec2(a * 1.9, y * 5.0), 0.0).g * 0.3;
		float snowline = 0.075 + patchy * 0.085;
		float lit3 = flank(dir, h3 - y, sun_lr, true);
		m = mix(m, mix(mix(cloud_dim, fog_col, 0.3), cloud_lit, 0.25 + 0.75 * lit3), smoothstep(snowline, snowline + 0.006, y) * 0.86);
		c = mix(m, fog_col, clamp((h3 - y) * 7.0, 0.0, 0.75));
	}
	if (y < h2) {
		vec3 m = mix(rock, fog_col, 0.42);
		// sunlit flanks
		m = mix(m, mix(m, flank_lit, 0.5), flank(dir, h2 - y, sun_lr, false) * (1.0 - night));
		m = mix(m, glow_col, max(sunside, 0.0) * 0.1 * step(0.5, ring(dir, 5.0, 0.9)));
		c = mix(m, fog_col, clamp((h2 - y) * 11.0, 0.0, 0.7));
	}
	if (y < h1) {
		vec3 m = mix(vec3(rock.r * 0.9, rock.g * 1.18, rock.b * 0.86), fog_col, 0.3);
		c = mix(m, fog_col, clamp((h1 - y) * 16.0, 0.0, 0.85));
	}
	if (y < -0.02) {
		c = mix(c, fog_col * 0.9, clamp((-y - 0.02) * 8.0, 0.0, 1.0));
	}
	COLOR = c;
}
