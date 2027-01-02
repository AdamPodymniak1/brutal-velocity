shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const int COUNT = 24;

uniform vec4 spine[24];
uniform vec4 rise[24];
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float seed = 0.0;
uniform float long = 30.0;
uniform float pleat = 0.5;
uniform float pleat_rate = 0.55;
uniform float rays = 1.0;
uniform float fringe = 0.06;
uniform float hot = 0.0;
uniform float solid = 0.0;
uniform vec3 low : source_color = vec3(0.34, 0.96, 0.62);
uniform vec3 mid : source_color = vec3(0.14, 0.62, 0.70);
uniform vec3 high : source_color = vec3(0.50, 0.26, 0.74);
uniform vec3 burn : source_color = vec3(0.98, 0.34, 0.58);
uniform vec2 grid = vec2(960.0, 540.0);
uniform float near_fade = 2.2;
uniform float veil = 0.80;
uniform float far_from = 700.0;
uniform float far_to = 1500.0;

varying float along;
varying float lit;
varying float dist;

vec4 smooth_at(vec4 a, vec4 b, vec4 c, vec4 d, float t) {
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}

vec4 spine_at(float u) {
	float f = clamp(u, 0.0, 1.0) * float(COUNT - 1);
	int i = clamp(int(floor(f)), 0, COUNT - 2);
	return smooth_at(spine[max(i - 1, 0)], spine[i], spine[i + 1], spine[min(i + 2, COUNT - 1)], f - float(i));
}

vec4 rise_at(float u) {
	float f = clamp(u, 0.0, 1.0) * float(COUNT - 1);
	int i = clamp(int(floor(f)), 0, COUNT - 2);
	return mix(rise[i], rise[i + 1], smoothstep(0.0, 1.0, f - float(i)));
}

float pick(float n) {
	return fract(sin(n * 12.9898 + seed * 4.137) * 43758.5453);
}

float wave(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(pick(i), pick(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	float u = UV.x;
	float v = UV.y;
	vec4 at = spine_at(u);
	vec4 up = rise_at(u);
	vec3 way = spine_at(u + 0.012).xyz - spine_at(u - 0.012).xyz;
	vec3 lift = normalize(up.xyz + vec3(0.0, 0.0001, 0.0));
	vec3 side = cross(way, lift);
	side = length(side) > 0.00001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	along = u * long;
	float fold = sin(along * pleat_rate + clock * 0.9 + seed) + 0.45 * sin(along * pleat_rate * 2.3 - clock * 1.4 + seed * 2.0);
	vec3 p = at.xyz + lift * max(at.w, 0.0) * v + side * fold * pleat * (0.25 + 0.75 * v);
	lit = up.w;
	VERTEX = p;
	dist = length((INV_VIEW_MATRIX[3].xyz) - (MODEL_MATRIX * vec4(p, 1.0)).xyz);
}

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[q.y * 4 + q.x] / 16.0 - 0.5;
}

void fragment() {
	vec2 cell = floor(SCREEN_UV * grid);
	vec2 shift = (cell + 0.5) / grid * VIEWPORT_SIZE - FRAGCOORD.xy;
	float u = UV.x + dFdx(UV.x) * shift.x + dFdy(UV.x) * shift.y;
	float v = clamp(UV.y + dFdx(UV.y) * shift.x + dFdy(UV.y) * shift.y, 0.0, 1.0);
	float s = along + dFdx(along) * shift.x + dFdy(along) * shift.y;
	float lean = s + v * 1.4 * sin(s * 0.11 + seed);
	float ray = wave(lean * 1.9 + clock * 0.7) * 0.55 + wave(lean * 5.3 - clock * 1.1) * 0.45;
	ray = mix(1.0, mix(0.30, 1.34, smoothstep(0.16, 0.84, ray)), rays);
	float bank = mix(1.0, 0.45 + 0.85 * wave(s * 0.17 - clock * 0.25 + seed), rays * 0.8);
	float foot = smoothstep(0.0, fringe, v);
	float top = mix(exp(-v * 2.3), 1.0 - 0.55 * v, solid) * smoothstep(1.0, 0.72, v);
	float ends = smoothstep(0.0, 0.05, u) * smoothstep(1.0, 0.95, u);
	vec3 tint = mix(low, mid, smoothstep(0.08, 0.55, v));
	tint = mix(tint, high, smoothstep(0.35, 0.95, v));
	tint = mix(tint, low * 1.15 + vec3(0.14), (1.0 - smoothstep(0.0, 0.16, v)) * 0.55);
	tint = mix(tint, mix(burn, vec3(1.0, 0.86, 0.90), 1.0 - smoothstep(0.0, 0.2, v)), hot);
	float near = smoothstep(near_fade * 0.25, near_fade, dist);
	float far = 1.0 - smoothstep(far_from, far_to, dist);
	vec3 col = tint * foot * top * ends * ray * bank * power * lit * near * far;
	col = floor(col * 26.0 + 0.5 + bayer(cell) * 0.9) / 26.0;
	col = max(col, vec3(0.0));
	float bright = max(col.r, max(col.g, col.b));
	ALBEDO = col / max(1.0, bright / 1.15);
	ALPHA = clamp(bright * veil, 0.0, 0.92);
	PREMUL_ALPHA_FACTOR = 1.0;
}
