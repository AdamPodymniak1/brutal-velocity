shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform vec3 pale : source_color = vec3(0.56, 0.49, 0.36);
uniform vec3 stain : source_color = vec3(0.20, 0.135, 0.075);
uniform vec3 deep : source_color = vec3(0.018, 0.012, 0.008);
uniform float grain = 46.0;
uniform float band = 1.72;

varying vec3 at;
varying vec3 way;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float egg(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r) - 1.0;
}

vec4 skull(vec2 p) {
	float d = min(egg(p, vec2(0.0, 0.06), vec2(0.155, 0.135)), max(abs(p.x) - 0.085 + max(-p.y - 0.05, 0.0) * 0.25, abs(p.y + 0.075) - 0.075) * 8.0);
	float hole = min(min(egg(vec2(abs(p.x), p.y), vec2(0.062, 0.005), vec2(0.040, 0.036)), egg(p, vec2(0.0, -0.052), vec2(0.018, 0.028))), max(abs(p.x) - 0.062, abs(p.y + 0.105) - 0.007) * 30.0);
	float tooth = smoothstep(0.25, 0.0, abs(fract(p.x * 38.0) - 0.5)) * step(abs(p.y + 0.105), 0.026) * step(abs(p.x), 0.066);
	return vec4(d, hole, tooth, 0.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(way);
	vec2 uv = n.y > 0.6 ? at.xz : (n.x > n.z ? at.zy : at.xy);
	uv = floor(uv * grain) / grain;
	float row = floor(uv.y / band);
	float v = uv.y - row * band;
	float lit = 0.0;
	float hue = 0.0;
	vec2 bend = vec2(0.0);
	if (v < 0.36) {
		float w = 0.35;
		float id = floor(uv.x / w + hash(vec2(row, 3.0)));
		vec2 p = vec2((uv.x / w + hash(vec2(row, 3.0)) - id - 0.5) * w, v - 0.18);
		float lean = (hash(vec2(id, row)) - 0.5) * 0.5;
		p = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * p;
		vec4 s = skull(p);
		float body = smoothstep(0.06, -0.10, s.x);
		lit = body * (0.55 + 0.45 * clamp(1.0 - length((p - vec2(-0.03, 0.09)) / 0.24), 0.0, 1.0)) * smoothstep(-0.12, 0.10, s.y) * (1.0 - 0.6 * s.z);
		hue = hash(vec2(id, row + 9.0));
		bend = p * 3.2 * body;
	} else {
		vec2 g = vec2(0.135, 0.118);
		vec2 q = vec2(uv.x, v - 0.36);
		float line = floor(q.y / g.y);
		q.x += mod(line, 2.0) * g.x * 0.5;
		vec2 id = vec2(floor(q.x / g.x), line + row * 13.0);
		vec2 p = (q - vec2(id.x + 0.5, line + 0.5) * g) + (vec2(hash(id), hash(id + 7.0)) - 0.5) * 0.022;
		float turn = hash(id + 3.0) * 6.28;
		vec2 e = vec2(cos(turn), sin(turn)) * 0.020;
		float d = min(length(p - e), length(p + e) * 1.06) - 0.042 - 0.012 * hash(id + 5.0);
		lit = smoothstep(0.010, -0.022, d) * (0.62 + 0.38 * clamp(1.0 - length(p - vec2(-0.012, 0.018)) / 0.06, 0.0, 1.0));
		lit *= 1.0 - 0.55 * smoothstep(0.012, 0.004, length(p)) * step(0.55, hash(id + 11.0));
		lit *= step(0.035, hash(id + 13.0));
		hue = hash(id + 17.0);
		bend = p * 9.0 * lit;
	}
	float blot = noise(uv * 0.55) * 0.6 + noise(uv * 1.9 + 7.0) * 0.4;
	float drip = noise(vec2(uv.x * 2.4, uv.y * 0.3));
	vec3 tone = mix(pale * (0.70 + 0.45 * hue), stain, clamp(smoothstep(0.40, 0.80, blot * 0.6 + drip * 0.5) * 0.85, 0.0, 1.0));
	ALBEDO = mix(deep, tone, clamp(lit, 0.0, 1.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	vec3 side = n.y > 0.6 ? vec3(1.0, 0.0, 0.0) : (n.x > n.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 lift = n.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(way + side * bend.x + lift * bend.y), 0.0)).xyz);
}
