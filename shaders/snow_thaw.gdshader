shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 fresh : source_color = vec3(0.80, 0.88, 0.97);
uniform vec3 shade : source_color = vec3(0.44, 0.57, 0.74);
uniform vec3 thin : source_color = vec3(0.34, 0.40, 0.43);
uniform float span = 29.0;
uniform float hold = 0.20;

varying vec3 spot;
varying float along;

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
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = 0.5 - VERTEX.z / span;
}

void fragment() {
	vec2 cell = floor(spot.xz * 34.0);
	vec2 at = cell / 34.0;
	float high = rise(at);
	float left = 1.0 - smoothstep(hold, 1.0, along);
	float bank = soft(at * vec2(0.9, 0.5) + 11.0) * 0.55 + soft(at * vec2(2.6, 1.5) + 5.0) * 0.30 + soft(at * 7.0) * 0.15;
	float cover = left * 1.24 - 0.14 - bank;
	float grain = hash(cell + 91.0);
	if (cover * 3.4 + 0.5 < grain) {
		discard;
	}
	vec3 col = mix(shade, fresh, smoothstep(0.22, 0.72, high + (grain - 0.5) * 0.10));
	ALBEDO = mix(thin, col, smoothstep(-0.12, 0.34, cover));
	ROUGHNESS = 0.92;
	SPECULAR = 0.22;
}
