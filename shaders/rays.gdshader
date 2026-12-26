shader_type canvas_item;
render_mode blend_add, unshaded;
// The rays of the sun across the picture: light that finds its way between the crowns of the trees, the towers and
// the clouds. The whole march is done at the corners of a coarse mesh (some nine hundred points), never pixel by
// pixel: a phone pays for one thin veil over the screen. See scripts/battle/rays.gd.
uniform sampler2D shot : filter_linear, repeat_disable;     // the 3D picture
uniform vec2 sun_uv = vec2(0.5, -0.4);
uniform float aspect = 1.78;
uniform float power = 0.0;
uniform vec3 tint = vec3(1.0, 0.86, 0.6);
uniform float sky_luma = 0.7;
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
const int STEPS = 22;
varying vec3 ray;       // how much, and the way to the sun

void vertex() {
	vec2 way = sun_uv - UV;
	vec2 real = way * vec2(aspect, 1.0);
	float far = length(real);
	// not farther than two thirds of the picture: beyond that the air has scattered it
	vec2 stride = way * min(1.0, 0.95 / max(far, 0.001)) / float(STEPS);
	float sum = 0.0;
	float all = 0.0;
	vec2 q = UV + stride * 0.5;
	for (int i = 0; i < STEPS; i++) {
		float w = 1.0 - 0.6 * float(i) / float(STEPS);
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			vec3 c = textureLod(shot, q, 0.0).rgb;
			float l = dot(c, vec3(0.3, 0.55, 0.15));
			// only the sky shines: a meadow in the sun is bright too, but it is green
			sum += w * smoothstep(sky_luma * 0.72, sky_luma * 1.02, l) * (1.0 - smoothstep(0.02, 0.10, c.g - max(c.r, c.b)));
		}
		all += w;
		q += stride;
	}
	float glow = exp(-far * 0.85);
	ray = vec3(sum / all * glow * power, real);
}

void fragment() {
	// thin and thick, turning slowly about the sun
	float a = atan(ray.z, ray.y);
	float n = texture(noise_tex, vec2(a * 0.55 + 0.13, TIME * 0.004)).g * 0.6 + texture(noise_tex, vec2(a * 1.7, 0.4 - TIME * 0.006)).g * 0.4;
	COLOR = vec4(tint * ray.x * (0.35 + 1.3 * smoothstep(0.30, 0.72, n)), 1.0);
}
