// The painted surfaces (tools/paint_surfaces.py): one array of sixteen tiles, one read each. r = tone (0.5 leaves the
// colour as it is), g and b = how the surface leans to the right and upward, a = who is who (each stone, tile or
// plank its own number). The relief is lit twice: by the turned normal, and by a painter's touch on the edges that
// look at the sun, which shows inside a flat tone too.
// Include after air.gdshaderinc.
global uniform sampler2DArray paint_tex : filter_linear_mipmap, repeat_enable;
const float P_ASHLAR = 0.0;
const float P_BRICK = 1.0;
const float P_RUBBLE = 2.0;
const float P_TILES = 3.0;
const float P_PLANKS = 4.0;
const float P_PLASTER = 5.0;
const float P_THATCH = 6.0;
const float P_COBBLES = 7.0;
const float P_BARK = 8.0;
const float P_ROCK = 9.0;
const float P_EARTH = 10.0;
const float P_TURF = 11.0;
const float P_CLOTH = 12.0;
const float P_LEATHER = 13.0;
const float P_STEEL = 14.0;
const float P_LITTER = 15.0;

// uv: right and up, in tiles
vec4 painted(float tile, vec2 uv) { return texture(paint_tex, vec3(uv.x, -uv.y, tile)); }
vec4 painted_grad(float tile, vec2 uv, vec2 dx, vec2 dy) { return textureGrad(paint_tex, vec3(uv.x, -uv.y, tile), vec2(dx.x, -dx.y), vec2(dy.x, -dy.y)); }

// the way the surface leans, in the space of `pos` (`uv` may be in any unit): zero where it is flat
vec3 paint_tilt(vec4 m, vec3 n, vec2 dx, vec2 dy, vec3 px, vec3 py) {
	float side = sign(dx.x * dy.y - dy.x * dx.y + 1e-12);
	vec3 t = (px * dy.y - py * dx.y) * side;
	vec3 b = (py * dx.x - px * dy.x) * side;
	t = normalize(t - n * dot(t, n) + vec3(1e-6, 0.0, 0.0));
	b = normalize(b - n * dot(b, n) + vec3(0.0, 1e-6, 0.0));
	return t * (m.g - 0.5) * 2.0 + b * (m.b - 0.5) * 2.0;
}
// how much an edge leaning that way is lit (sun: toward the sun, same space)
float paint_light(vec3 tilt, vec3 sun) { return clamp(dot(tilt, sun), -0.45, 0.5); }
