shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 fresh : source_color = vec3(0.80, 0.88, 0.97);
uniform vec3 shade : source_color = vec3(0.44, 0.57, 0.74);

uniform bool moves_with_object = false;
global uniform vec3 world_drift;

varying vec3 spot;
varying vec3 face;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p)) + 65536);
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2654435769u;
	h ^= h >> 15u;
	return float(h & 0xffffffu) / 16777215.0;
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float rise(vec2 p) {
	return soft(p * vec2(0.55, 0.38)) * 0.62 + soft(p * vec2(1.7, 1.2) + 7.3) * 0.26 + soft(p * 5.1 + 3.1) * 0.12;
}

void vertex() {
	spot = moves_with_object ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - world_drift;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 at = floor(spot.xz * 34.0) / 34.0 + spot.y * 0.13;
	float high = rise(at);
	vec2 slope = vec2(rise(at + vec2(0.12, 0.0)) - high, rise(at + vec2(0.0, 0.12)) - high) / 0.12;
	vec3 col = mix(shade, fresh, smoothstep(0.22, 0.72, high + (hash(floor(at * 34.0)) - 0.5) * 0.10));
	ALBEDO = col;
	vec3 up = normalize(face - vec3(slope.x, 0.0, slope.y) * 0.42 * abs(face.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.22;
}
