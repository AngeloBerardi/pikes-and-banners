shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled, shadows_disabled;
#define AIR_RIM 0.0
#include "res://shaders/air.gdshaderinc"
// Butterflies over the meadow (scripts/battle/meadow.gd): a few that wander round the point the
// camera looks at, over the height picture of the field, and keep away from the wind and the snow.
// UV.x = -1 / 1 on the wings (0 on the body), UV.y = from the body to the edge.
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 height_rect;
uniform vec2 center = vec2(0.0);
uniform float radius = 20.0;
varying vec3 col;
varying vec2 wuv;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - root;
	float id = fract(sin(dot(root.xz, vec2(12.99, 78.23))) * 43758.5);
	float t = TIME * (0.35 + 0.2 * id) + id * 60.0;
	vec2 roam = vec2(sin(t) + 0.6 * sin(t * 2.3 + 1.0), cos(t * 0.8) + 0.6 * cos(t * 1.9)) * 2.4;
	vec2 go = vec2(cos(t) + 1.38 * cos(t * 2.3 + 1.0), -0.8 * sin(t * 0.8) - 1.14 * sin(t * 1.9));
	vec2 off = mod(root.xz + roam - center + radius, 2.0 * radius) - radius;
	vec2 wp = center + off;
	vec4 ht = textureLod(height_tex, (wp - height_rect.xy) * height_rect.zw, 0.0);
	float flap = sin(TIME * (15.0 + 7.0 * id) + id * 40.0) * smoothstep(-0.7, -0.2, sin(t * 1.7));
	float a = flap * 1.05 * UV.x;
	vec2 w = vec2(local.x * cos(a), abs(local.x) * sin(abs(a)) * sign(flap));
	local.x = w.x;
	local.y += w.y;
	vec2 dir = normalize(go + vec2(0.001));
	vec3 turned = vec3(local.x * -dir.y - local.z * dir.x, local.y, local.x * dir.x - local.z * dir.y);
	float up = 0.7 + 0.45 * sin(t * 2.7) + 0.12 * flap;
	VERTEX = vec3(wp.x, ht.r + up, wp.y) + turned * step(0.3, ht.g);
	NORMAL = vec3(0.0, 1.0, 0.0);
	col = id < 0.3 ? vec3(0.95, 0.88, 0.62) : (id < 0.55 ? vec3(0.90, 0.36, 0.06) : (id < 0.8 ? vec3(0.22, 0.38, 0.85) : vec3(0.92, 0.92, 0.90)));
	wuv = UV;
	AIR_VERTEX(VERTEX);
}

void fragment() {
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 c = mix(col, vec3(0.06, 0.045, 0.04), smoothstep(0.70, 0.86, wuv.y));
	ALBEDO = abs(wuv.x) < 0.5 ? vec3(0.07, 0.05, 0.04) : c;
	AIR_FRAGMENT;
}
