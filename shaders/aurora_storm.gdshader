shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform float clock = 0.0;
uniform float power = 1.0;
uniform vec3 green : source_color = vec3(0.30, 0.95, 0.62);
uniform vec3 teal : source_color = vec3(0.16, 0.66, 0.74);
uniform vec3 violet : source_color = vec3(0.50, 0.30, 0.78);
uniform float sink : hint_range(0.0, 1.0) = 0.0;
uniform float vortex : hint_range(0.0, 1.0) = 0.0;
uniform float unravel : hint_range(0.0, 1.0) = 0.0;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;

float pick(int n, int seed) {
	uint h = uint(n) * 1597334677u ^ uint(seed + 11) * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65535.0;
}

float wave(float turn, int cells, float shift, int seed) {
	float x = turn * float(cells) + shift;
	float i = floor(x);
	float f = x - i;
	f = f * f * (3.0 - 2.0 * f);
	int a = int(i) % cells;
	a = a < 0 ? a + cells : a;
	int b = a + 1 == cells ? 0 : a + 1;
	return mix(pick(a, seed), pick(b, seed), f);
}

float drape(float turn, int cells, float shift, int seed) {
	return wave(turn, cells, shift, seed) * 0.55 + wave(turn, cells * 2 + 1, shift * 2.13, seed + 31) * 0.30 + wave(turn, cells * 5 - 2, shift * 4.7, seed + 67) * 0.15;
}

vec3 curtain(float a, float e, int seed, float line, float sway, float tall, float gain) {
	float t = clock;
	float s = float(seed);
	float u = a / TAU;
	float bend = sway * (sin(a * 2.0 + s * 2.1 + t * 0.035) + 0.45 * sin(a * 4.0 - t * 0.051 + s * 5.3));
	float pleat = a * 13.0 + s * 3.0 + t * 0.16 + 2.2 * sin(a * 5.0 - t * 0.07);
	float ruffle = 0.030 * sin(pleat) + 0.012 * sin(a * 31.0 - t * 0.23 + s);
	float foot = line + bend + ruffle - sink * (0.16 + 0.12 * sin(a * 3.0 + s));
	float reach = tall * (0.45 + 0.95 * drape(u, 16, t * 0.022, seed + 1));
	float h = (e - foot) / reach;
	float edge = smoothstep(-0.075, 0.035, e - foot);
	float slant = u + (e - foot) * sin(a - 0.35) * 0.066;
	float fold = 0.5 + 0.5 * cos(pleat);
	float rays = drape(slant, 210, t * 0.10, seed + 4) * 0.6 + drape(slant, 470, -t * 0.16, seed + 7) * 0.4;
	float top = smoothstep(0.62, 1.30, e);
	rays = mix(rays, drape(slant, 34, t * 0.05, seed + 4), top * 0.85);
	rays = mix(0.42, 1.22, smoothstep(0.18, 0.82, rays)) * mix(0.62, 1.22, mix(fold, 0.6, top * 0.6));
	float patchy = smoothstep(0.26, 0.76, drape(u, 9, -t * 0.017, seed + 9));
	float body = edge * exp(-max(h, 0.0) * 2.5) * smoothstep(2.0, 0.6, h);
	vec3 tint = mix(green, teal, smoothstep(0.10, 0.62, h));
	tint = mix(tint, violet, smoothstep(0.34, 1.05, h));
	tint = mix(tint, green * 1.25 + vec3(0.10), (1.0 - smoothstep(0.0, 0.14, h)) * 0.5);
	float fate = drape(slant, 17, 3.0, seed + 21) * 0.50 + drape(slant, 61, 5.0, seed + 23) * 0.18 + 0.32 * clamp(e / 1.45, 0.0, 1.0);
	float when = unravel * 1.50 - 0.16 - fate;
	float left = 1.0 - smoothstep(-0.26, 0.05, when);
	float ember = smoothstep(-0.28, -0.05, when) * (1.0 - smoothstep(-0.05, 0.16, when)) * step(0.0001, unravel);
	vec3 glow = mix(mix(green, teal, smoothstep(0.0, 0.5, h)), violet, smoothstep(0.25, 0.9, h));
	vec3 thread = glow * ember * edge * exp(-max(h, 0.0) * 1.7) * (0.35 + 0.75 * rays) * 0.75;
	return (tint * body * rays * patchy * left + thread * mix(patchy, 1.0, 0.25)) * gain;
}

void fragment() {
	float a = (UV.x - 0.5) * TAU;
	float e = radians(mix(90.0, -5.0, UV.y));
	float pull = vortex * smoothstep(0.1, 1.45, e);
	a += pull * (1.25 * e + clock * 0.14);
	a = mod(a + PI, TAU) - PI;
	vec3 col = vec3(0.0);
	col += curtain(a, e, 1, 0.36, 0.105, 0.42, 0.95);
	col += curtain(a, e, 2, 0.66, 0.140, 0.52, 0.62);
	col += curtain(a, e, 3, 0.20, 0.060, 0.22, 0.45);
	col += curtain(a, e, 5, 0.98, 0.120, 0.44, 0.42) * smoothstep(1.50, 1.18, e);
	float haze = smoothstep(0.95, 0.10, e) * (0.35 + 0.65 * drape(a / TAU, 6, clock * 0.012, 12));
	col += mix(teal, green, 0.4) * 0.055 * haze;
	float eye = smoothstep(1.50, 1.57, e);
	col *= mix(1.0, (0.55 + 1.1 * (0.5 + 0.5 * cos(a * 5.0 - e * 7.0 + clock * 0.6))) * (1.0 - eye * 0.8), vortex * smoothstep(0.5, 1.2, e));
	col *= power;
	col += vec3(0.62, 0.34, 0.20) * dawn * exp(-max(e, 0.0) * 5.5) * (0.35 + 0.65 * pow(0.5 + 0.5 * cos(a), 2.0));
	COLOR = vec4(col / (1.0 + col * 0.28), 1.0);
}
