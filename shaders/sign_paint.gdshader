shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 tint : source_color = vec3(0.86, 0.82, 0.70);
uniform float worn = 0.4;
uniform float grain = 0.03;
varying vec2 spot;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = vec2(w.x + w.z, w.y);
}

void fragment() {
	vec2 p = floor(spot / grain) * grain;
	float gone = cloud(p * 4.0) * 0.5 + cloud(p * 13.0) * 0.5;
	if (gone > 1.12 - worn * 0.5) {
		discard;
	}
	vec3 col = tint * (0.80 + 0.28 * cloud(p * 7.0 + 4.0));
	ALBEDO = col;
	EMISSION = col * 0.14;
	ROUGHNESS = 0.9;
}
