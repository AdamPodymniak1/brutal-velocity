const int PATH_WIDE = 1024;
const float SEG_LEN = 38.5;
const float GIRTH = 5.5;

uniform sampler2D path_tex : filter_nearest, repeat_disable;
uniform int path_count = 4;
uniform float head_s = 0.0;
uniform float body_len = 2600.0;
uniform float swim = 0.0;
uniform float swim_t = 0.0;
uniform vec2 bend = vec2(0.0);
uniform float writhe = 0.0;
uniform float flow = 0.0;

float slide_on() {
	return fract(flow / SEG_LEN) * SEG_LEN;
}

float true_seg(int i) {
	return mod(float(i) + floor(flow / SEG_LEN), 512.0);
}

vec3 path_texel(int i, int row) {
	int k = clamp(i, 0, path_count - 1);
	return texelFetch(path_tex, ivec2(k % PATH_WIDE, (k / PATH_WIDE) * 2 + row), 0).xyz;
}

void path_frame(float s, out vec3 p, out vec3 t, out vec3 u, out vec3 r) {
	float c = clamp(s, 3.0, float(path_count) - 5.01);
	int i = int(floor(c));
	float f = c - float(i);
	vec3 b = path_texel(i, 0);
	vec3 d = path_texel(i + 1, 0);
	p = mix(b, d, f);
	t = normalize(mix(path_texel(i + 3, 0) - path_texel(i - 3, 0), path_texel(i + 4, 0) - path_texel(i - 2, 0), f));
	u = mix(path_texel(i, 1), path_texel(i + 1, 1), f);
	r = normalize(cross(t, u));
	u = cross(r, t);
	p += t * (s - c);
}

void body_frame(float d, out vec3 p, out vec3 t, out vec3 u, out vec3 r) {
	path_frame(head_s - d, p, t, u, r);
	float wave = swim * smoothstep(0.0, 90.0, d);
	p += u * wave * 9.0 * sin(d * 0.016 - swim_t * 1.5) + r * wave * 7.0 * sin(d * 0.011 - swim_t * 1.1);
	float neck = 1.0 - smoothstep(0.0, 200.0, d);
	p += (r * bend.x + u * bend.y) * neck * neck;
	p += (r * sin(d * 0.04 - swim_t * 9.0) + u * cos(d * 0.033 + swim_t * 7.0)) * writhe * 4.0;
}

float body_size(float d) {
	float front = mix(0.86, 1.0, smoothstep(0.0, 130.0, d));
	float back = mix(0.20, 1.0, smoothstep(0.0, 350.0, body_len - d)) * smoothstep(-2.0, 28.0, body_len - d);
	return front * back;
}
