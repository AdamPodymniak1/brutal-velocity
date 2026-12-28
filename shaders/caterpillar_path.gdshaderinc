const int PATH_WIDE = 1024;
const int NECK_POINTS = 12;
const float NECK_STEP = 4.0;
const float SEG_LEN = 7.0;

uniform sampler2D path_tex : filter_nearest, repeat_disable;
uniform int path_count = 4;
uniform float head_s = 0.0;
uniform float body_len = 640.0;
uniform float gait = 0.0;
uniform float flow = 0.0;
uniform float neck_on = 0.0;
uniform vec3 neck[NECK_POINTS];
uniform float writhe = 0.0;

float slide_on() {
	return fract(flow / SEG_LEN) * SEG_LEN;
}

float true_seg(int i) {
	return float(i) + floor(flow / SEG_LEN);
}

vec3 path_texel(int i, int row) {
	int k = clamp(i, 0, path_count - 1);
	return texelFetch(path_tex, ivec2(k % PATH_WIDE, (k / PATH_WIDE) * 2 + row), 0).xyz;
}

void path_frame(float s, out vec3 p, out vec3 t, out vec3 u, out vec3 r) {
	float c = clamp(s, 1.0, float(path_count) - 3.01);
	int i = int(floor(c));
	float f = c - float(i);
	vec3 a = path_texel(i - 1, 0);
	vec3 b = path_texel(i, 0);
	vec3 d = path_texel(i + 1, 0);
	vec3 e = path_texel(i + 2, 0);
	p = mix(b, d, f) + (mix(a + d - 2.0 * b, b + e - 2.0 * d, f)) * (f * f - f) * 0.25;
	t = normalize(mix(d - a, e - b, f));
	u = mix(path_texel(i, 1), path_texel(i + 1, 1), f);
	r = normalize(cross(t, u));
	u = cross(r, t);
	p += t * (s - c);
}

void body_frame(float d, out vec3 p, out vec3 t, out vec3 u, out vec3 r) {
	path_frame(head_s - d, p, t, u, r);
	float reach = NECK_STEP * float(NECK_POINTS - 1);
	if (neck_on > 0.001 && d < reach) {
		float x = clamp(d / NECK_STEP, 0.0, float(NECK_POINTS) - 1.001);
		int i = int(floor(x));
		float f = x - float(i);
		vec3 a = neck[max(i - 1, 0)];
		vec3 b = neck[i];
		vec3 c = neck[i + 1];
		vec3 e = neck[min(i + 2, NECK_POINTS - 1)];
		vec3 q = 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - e) * f * f + (3.0 * b - a - 3.0 * c + e) * f * f * f);
		vec3 along = normalize(mix(a - c, b - e, f));
		float k = neck_on * smoothstep(reach, reach - 10.0, d);
		p = mix(p, q, k);
		t = normalize(mix(t, along, k));
		r = normalize(cross(t, u));
		u = cross(r, t);
	}
	float squirm = writhe * sin(d * 0.21 - TIME * 7.0) * smoothstep(0.0, 14.0, d);
	p += r * squirm * 1.5 + u * writhe * sin(d * 0.17 + TIME * 5.3) * 0.9;
}

float body_size(float d) {
	float front = mix(0.84, 1.0, smoothstep(0.0, 24.0, d));
	float back = mix(0.22, 1.0, smoothstep(0.0, 62.0, body_len - d)) * smoothstep(-0.5, 5.0, body_len - d);
	return front * back;
}

float body_pulse(float d) {
	return 1.0 + 0.032 * sin(d * 0.448 + gait * 0.8) + 0.014 * sin(TIME * 1.35 + d * 0.06);
}
