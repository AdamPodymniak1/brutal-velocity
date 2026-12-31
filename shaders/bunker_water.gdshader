shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform vec3 tone : source_color = vec3(0.055, 0.062, 0.050);
uniform vec3 scum : source_color = vec3(0.20, 0.19, 0.13);
uniform vec2 flow = vec2(0.0, 0.0);
uniform float ripple = 0.22;
uniform float grain = 9.0;

varying vec3 at;

float hash(vec2 p) {
	vec3 q = fract(vec3(mod(p, 512.0).xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = floor(at.xz * grain) / grain + flow * floor(TIME * 14.0) / 14.0;
	float t = floor(TIME * 9.0) / 9.0;
	float e = 0.12;
	float h = noise(p * 0.9 + t * 0.35) + 0.55 * noise(p * 2.3 - t * 0.5);
	float hx = noise((p + vec2(e, 0.0)) * 0.9 + t * 0.35) + 0.55 * noise((p + vec2(e, 0.0)) * 2.3 - t * 0.5);
	float hz = noise((p + vec2(0.0, e)) * 0.9 + t * 0.35) + 0.55 * noise((p + vec2(0.0, e)) * 2.3 - t * 0.5);
	float near = 1.0 - smoothstep(5.0, 28.0, length(VERTEX));
	vec3 n = normalize(vec3((h - hx) * ripple * near, 0.55, (h - hz) * ripple * near));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float film = smoothstep(0.95, 1.25, noise(p * 0.35) + 0.5 * noise(p * 1.7));
	ALBEDO = mix(tone * (0.86 + 0.34 * h), scum, film * 0.7);
	ROUGHNESS = mix(mix(0.55, 0.30, near), 0.7, film);
	SPECULAR = mix(0.10, 0.24, near);
	METALLIC = 0.0;
}
