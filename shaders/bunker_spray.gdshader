shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.62, 0.66, 0.58);
uniform float speed = 5.0;
uniform float thick = 0.5;
uniform bool disc = false;

varying vec3 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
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
	float t = floor(TIME * 24.0) / 24.0;
	float n;
	float keep = thick;
	if (disc) {
		vec2 q = floor((UV - 0.5) * 40.0) / 40.0;
		float r = length(q) * 2.0;
		n = noise(vec2(atan(q.y, q.x) * 4.0, r * 5.0 - t * speed));
		keep = thick * (1.0 - smoothstep(0.30, 1.0, r));
	} else {
		vec2 q = vec2(floor(UV.x * 40.0) / 40.0, floor(at.y * 16.0) / 16.0);
		n = 0.65 * noise(vec2(q.x * 20.0, q.y * 0.9 + t * speed)) + 0.35 * noise(vec2(q.x * 38.0, q.y * 3.2 + t * speed * 2.6));
		keep = thick * mix(1.3, 0.92, UV.y);
	}
	if (n > keep) {
		discard;
	}
	ALBEDO = tone * (0.35 + 0.95 * (1.0 - n / max(keep, 0.01)));
	ROUGHNESS = 0.8;
}
