shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.135, 0.14, 0.042);
uniform vec3 murk : source_color = vec3(0.33, 0.33, 0.085);
uniform vec3 foam : source_color = vec3(0.44, 0.42, 0.17);
uniform float half_x = 28.0;
uniform float half_z = 19.0;

varying vec3 spot;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bubbles(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float ring = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = vec2(float(x), float(y));
			float h = hash(i + c);
			float age = fract(t * (0.22 + h * 0.34) + h * 7.0);
			vec2 at = c + 0.25 + 0.5 * vec2(hash(i + c + 3.7), hash(i + c + 9.1));
			float r = mix(0.04, 0.10 + h * 0.24, age);
			float d = length(f - at);
			ring = max(ring, step(h, 0.34) * (1.0 - smoothstep(0.86, 1.0, age)) * smoothstep(0.075, 0.02, abs(d - r)));
		}
	}
	return ring;
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = VERTEX.xz;
}

void fragment() {
	vec2 p = floor(spot.xz * 14.0) / 14.0;
	vec2 own = floor(UV * 14.0) / 14.0;
	float t = floor(TIME * 12.0) / 12.0;
	float swirl = noise(p * 0.22 + vec2(t * 0.05, -t * 0.03));
	float body = noise(p * 0.7 + swirl * 2.6 + vec2(-t * 0.10, t * 0.07)) * 0.65 + noise(p * 2.1 - vec2(t * 0.16, t * 0.05)) * 0.35;
	body = floor(body * 7.0) / 7.0;
	float edge = min(half_x - abs(own.x), half_z - abs(own.y));
	float scum = smoothstep(1.5, 0.0, edge + noise(p * 1.4 + t * 0.12) * 1.3);
	float ring = bubbles(p * 0.62, t) + 0.6 * bubbles(p * 1.35 + 17.0, t * 1.3);
	vec3 col = mix(deep, murk, smoothstep(0.22, 0.78, body));
	col = mix(col, foam, clamp(ring * 0.75 + scum * 0.8 + step(0.80, body) * 0.35, 0.0, 1.0));
	ALBEDO = col;
	EMISSION = col * 0.22;
	ROUGHNESS = 0.42;
	SPECULAR = 0.22;
}
