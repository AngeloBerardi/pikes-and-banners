// Open-air light: the one lighting model of the whole 3D world.
//  - two flat tones, as in a painted background: a warm sunlit side and a cool shade of the same
//    colour (deeper and a little richer), with one short clean step between them;
//  - a thin bright rim where the sun grazes a silhouette;
//  - the shadows of clouds sliding over the land;
//  - aerial perspective: distance turns everything pale blue, warm toward the sun.
// All colours come from global parameters set by Look (time of day and weather).
// A shader that includes this uses `render_mode ambient_light_disabled`, calls AIR_VERTEX(world_pos)
// in vertex(), and in fragment() writes ALBEDO, then AIR_FRAGMENT.
// Optional defines before the include: AIR_EDGE (where the shade starts), AIR_SOFT (width of the
// border), AIR_RIM (strength of the rim), AIR_TRANS (light through leaves).
global uniform vec4 curve;       // xy: the point the horizon falls away from; z: how fast (0: flat)
global uniform vec3 sun_col;
global uniform vec3 shade_col;
global uniform vec3 rim_col;
global uniform vec3 fog_col;
global uniform vec3 glow_col;
global uniform vec4 fog_par;      // start distance, density, strongest amount, thinning with height
global uniform float cloud_amt;   // darkness of the cloud shadows
global uniform vec3 sun_dir;      // world, toward the sun
global uniform vec4 wind;         // xy direction, z strength
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

#ifndef AIR_EDGE
#define AIR_EDGE 0.18
#endif
#ifndef AIR_SOFT
#define AIR_SOFT 0.11
#endif
#ifndef AIR_RIM
#define AIR_RIM 0.35
#endif

varying vec3 air_pos;
varying float air_cld;

float air_cloud(vec2 p, float t) {
	vec2 uv = p * 0.0021 - wind.xy * t * 0.0045;
	float n = texture(noise_tex, uv).r * 0.82 + texture(noise_tex, uv * 3.3).g * 0.18;
	return smoothstep(0.58, 0.66, n) * cloud_amt;
}

vec4 air_fog(vec3 wpos, vec3 cam) {
	vec3 d = wpos - cam;
	float dist = length(d);
	float a = 1.0 - exp(-max(dist - fog_par.x, 0.0) * fog_par.y);
	a *= fog_par.z * clamp(1.0 - max(wpos.y, 0.0) * fog_par.w, 0.35, 1.0);
	float s = pow(max(dot(d / max(dist, 0.001), sun_dir), 0.0), 4.0);
	return vec4(mix(fog_col, glow_col, s), clamp(a, 0.0, 1.0));
}

// the world is round: far from the point looked at, everything sinks below the horizon
#define AIR_VERTEX(wp) air_pos = (wp); if (curve.z > 0.0) { vec2 air_c = air_pos.xz - curve.xy; VERTEX.y -= dot(air_c, air_c) * curve.z / max(MODEL_MATRIX[1][1], 0.01); }
#define AIR_FRAGMENT air_cld = air_cloud(air_pos.xz, TIME); FOG = air_fog(air_pos, CAMERA_POSITION_WORLD); ROUGHNESS = 1.0

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (!LIGHT_IS_DIRECTIONAL) {
		// a fire or a lamp only adds its own glow, near it: the tones below belong to the sun alone
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.3 + 0.7 * clamp(nl, 0.0, 1.0)) * 0.3183;
	} else {
		// painted cel light: every surface has a lit tone and a shade tone, with one short clean step
		// between them (the soft width of each material is kept, only tightened)
		float band = smoothstep(AIR_EDGE - AIR_SOFT * 0.42, AIR_EDGE + AIR_SOFT * 0.42, nl);
		float cast_s = smoothstep(0.32, 0.68, ATTENUATION);
		float lit = band * cast_s * (1.0 - air_cld);
		// the shade of a colour is its own: deeper and a little richer, as a painter mixes it, never grey
		vec3 a = max(ALBEDO, vec3(0.003));
		float al = dot(a, vec3(0.3, 0.55, 0.15));
		vec3 rich = clamp(max(mix(vec3(al), a, 1.32), vec3(0.0)) / a, vec3(0.6), vec3(1.65));
		vec3 col = mix(shade_col * mix(vec3(1.0), rich, 0.85), sun_col, lit);
		// only a whisper of form inside each tone: flat colour reads as paint
		col *= 0.95 + 0.07 * clamp(nl, 0.0, 1.0) * lit + 0.04 * (1.0 - lit) * clamp(nl + 1.0, 0.0, 1.0);
		float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		col += rim_col * smoothstep(0.55, 0.85, f) * (0.1 + 0.9 * lit) * AIR_RIM * 0.8;
#ifdef AIR_TRANS
		// leaves glow when the sun is behind them
		float back = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0);
		col += sun_col * vec3(0.9, 1.0, 0.45) * back * cast_s * AIR_TRANS;
#endif
		DIFFUSE_LIGHT += col;
	}
}
