shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Shafts of sun standing in the air, one leaf of light each, turned to the eye about the way of the sun. They stand on
// a net fixed to the ground and shine where a gap between two clouds passes over them (the same clouds whose shadows
// run on the land), so they wander over the field with the wind. See scripts/battle/rays.gd.
global uniform vec3 sun_dir;
global uniform vec4 wind;
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 focus = vec3(0.0);         // what the eye looks at
uniform float cell = 24.0;              // the net
uniform vec2 thick = vec2(4.0, 9.0);
uniform float tall = 46.0;
uniform float power = 0.0;
uniform float share = 0.5;              // how many of the places in the net have one
uniform vec3 tint = vec3(1.0, 0.88, 0.62);
varying float lit;
varying vec2 at;
varying flat float thread;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec2 id = floor(focus.xz / cell) + INSTANCE_CUSTOM.xy;
	vec2 foot = (id + vec2(h1(id), h1(id + 7.3))) * cell;
	float r = h1(id + 3.1);
	thread = r * 6.28;
	float n = textureLod(noise_tex, foot * 0.0021 - wind.xy * TIME * 0.0045, 0.0).r * 0.82 + textureLod(noise_tex, foot * 0.00693 - wind.xy * TIME * 0.01485, 0.0).g * 0.18;
	float gap = smoothstep(0.42, 0.52, n) * (1.0 - smoothstep(0.565, 0.61, n));
	// where the sky is wide open a few faint ones are left
	gap = max(gap, 0.34 * step(r, share * 0.4) * (1.0 - smoothstep(0.565, 0.61, n)));
	gap *= step(r, share) * 1.15;
	vec3 up = normalize(sun_dir + vec3(0.0, 0.25, 0.0));
	vec3 base = vec3(foot.x, focus.y, foot.y);
	vec3 eye = CAMERA_POSITION_WORLD - base;
	vec3 side = normalize(cross(up, eye));
	float wide = mix(thick.x, thick.y, h1(id + 11.0));
	at = vec2(UV.x * 2.0 - 1.0, UV.y);
	// they open a little on their way down
	vec3 p = base + up * (UV.y * tall - tall * 0.08) + side * at.x * wide * (1.0 - 0.35 * UV.y);
	// seen against the sun they burn, with the sun behind the eye they are hardly there
	float toward = dot(normalize(base + up * 6.0 - CAMERA_POSITION_WORLD), sun_dir);
	float away = distance(CAMERA_POSITION_WORLD, base + up * clamp(dot(eye, up), 0.0, tall));
	lit = power * gap * (1.0 - 0.45 * r) * mix(0.10, 1.0, smoothstep(-0.7, 0.5, toward)) * smoothstep(cell * 0.25, cell * 0.9, away) * smoothstep(cell * 3.6, cell * 2.2, distance(foot, focus.xz));
	// one that would hardly show is not drawn at all
	if (lit < 0.035) { p = CAMERA_POSITION_WORLD; }
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float edge = 1.0 - at.x * at.x;
	float threads = 1.0 + 0.32 * sin(at.x * 9.0 + thread) + 0.22 * sin(at.x * 21.0 - thread * 3.0);
	float along = smoothstep(0.0, 0.22, at.y) * (1.0 - smoothstep(0.35, 1.0, at.y));
	ALBEDO = tint * lit * edge * edge * threads * along;
	ALPHA = 1.0;
}
