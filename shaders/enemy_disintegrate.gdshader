shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo_color : source_color = vec4(0.14, 0.15, 0.19, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.30, 0.18, 1.0);
uniform vec4 base_emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float base_emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.44;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.35;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.01, 0.30) = 0.11;
uniform float noise_scale : hint_range(1.0, 16.0) = 5.2;

varying vec3 local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	v += 0.65 * noise3(p);
	v += 0.35 * noise3(p * 2.15 + vec3(13.7, 7.3, 19.1));
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 em = base_emission_color.rgb * base_emission_energy;
	vec3 col = albedo_color.rgb;
	if (dissolve > 0.001) {
		float n = fbm3(local_pos * noise_scale);
		float thresh = dissolve * (1.0 + edge_width * 1.15);
		if (n < thresh - edge_width) {
			discard;
		}
		float edge_t = 1.0 - smoothstep(thresh - edge_width, thresh, n);
		float char_t = 1.0 - smoothstep(thresh, thresh + edge_width * 0.85, n);
		col = mix(col, vec3(0.03, 0.03, 0.04), char_t * 0.85);
		vec3 hot = mix(edge_color.rgb, vec3(1.0, 0.96, 0.88), edge_t * 0.65);
		em += hot * (edge_t * 7.5);
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	EMISSION = em;
}
