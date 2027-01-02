shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 pale : source_color = vec3(0.60, 0.68, 0.74);
uniform vec3 deep : source_color = vec3(0.045, 0.060, 0.080);
uniform vec3 haze : source_color = vec3(0.215, 0.310, 0.385);
uniform float roll = 0.0;
uniform float swell = 1.0;
uniform vec2 span = vec2(1500.0, 430.0);

varying vec2 spot;
varying float veil;

const float BAYER[16] = float[16](0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34);

float hash1(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 4096);
	uint h = q.x * 1597334677u ^ q.y * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	return float((h ^ (h >> 13u)) & 65535u) / 65535.0;
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 puff(vec2 p) {
	vec2 i = floor(p);
	float high = 0.0;
	float glow = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 at = c + 0.15 + 0.7 * vec2(hash1(c), hash1(c + 91.0));
			vec2 d = p - at;
			float r = 0.62 + 0.38 * hash1(c + 37.0);
			float h = 1.0 - dot(d, d) / (r * r);
			if (h > high) {
				high = h;
				glow = 0.5 + 0.5 * clamp((d.y * 0.9 + d.x * 0.35) / r, -1.0, 1.0);
			}
		}
	}
	return vec2(sqrt(high), glow);
}

void vertex() {
	spot = UV * span;
	float lump = soft(vec2(spot.x / 130.0, spot.y / 100.0 - roll * 0.16));
	float fold = soft(vec2(spot.x / 52.0 + 7.0, spot.y / 44.0 - roll * 0.30));
	VERTEX.z += (lump - 0.5) * 130.0 + (fold - 0.5) * 50.0;
	VERTEX.y += (lump - 0.5) * 120.0 * UV.y;
	float side = (UV.x - 0.5) * 2.0;
	float lag = clamp(swell * 1.7 - 0.7 * (0.35 * side * side + 0.65 * soft(vec2(spot.x / 210.0, 3.0))), 0.0, 1.0);
	lag = lag * lag * (3.0 - 2.0 * lag);
	VERTEX.y = mix(-190.0, VERTEX.y, 0.10 + 0.90 * lag);
	veil = lag;
}

void fragment() {
	float gap = length(VERTEX);
	float grid = clamp(exp2(floor(log2(gap / 240.0))) * 0.8, 0.05, 1.6);
	vec2 p = floor(spot / grid) * grid;
	float tall = p.y / span.y;
	p.x += (soft(p / 70.0 + vec2(0.0, -roll * 0.22)) - 0.5) * 46.0;
	p.y += (soft(p / 62.0 + vec2(19.0, -roll * 0.26)) - 0.5) * 40.0;
	vec2 big = puff(p / 96.0 + vec2(0.0, -roll * 0.13));
	vec2 mid = puff(p / 41.0 + vec2(5.3, -roll * 0.27));
	vec2 low = puff(p / 15.0 + vec2(11.7, -roll * 0.55));
	float body = big.x * 0.50 + mid.x * 0.32 + low.x * 0.18;
	float lit = big.y * big.x * 0.46 + mid.y * mid.x * 0.34 + low.y * low.x * 0.20;
	float murk = 0.0;
	float part = 0.5;
	vec2 at = p / 26.0 + vec2(body, lit) * 0.8;
	for (int i = 0; i < 5; i++) {
		murk += soft(at + vec2(float(i) * 3.7, -roll * (0.5 + 0.35 * float(i)))) * part;
		at = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * at;
		part *= 0.55;
	}
	float near = 1.0 - smoothstep(110.0, 420.0, gap);
	lit = smoothstep(0.16, 0.78, lit * (0.50 + 0.72 * tall));
	lit = mix(lit, smoothstep(0.28, 0.86, murk) * 0.8, near);
	if (1.0 - tall < 0.03 + 0.22 * (1.0 - body)) {
		discard;
	}
	float mist = smoothstep(0.02, 0.55, veil) * mix(1.0, smoothstep(0.0, 0.34, 1.0 - tall - 0.22 * (1.0 - body)), 1.0 - smoothstep(0.55, 1.0, veil));
	ivec2 dot_at = ivec2(FRAGCOORD.xy * (540.0 / VIEWPORT_SIZE.y)) % ivec2(4);
	if (mist < BAYER[dot_at.y * 4 + dot_at.x]) {
		discard;
	}
	vec3 bulk = mix(deep, pale, floor(lit * mix(15.0, 60.0, near) + 0.5) / mix(15.0, 60.0, near));
	ALBEDO = mix(haze, bulk, smoothstep(0.15, 0.95, veil));
}
