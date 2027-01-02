shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6, 0.58, 0.52);
uniform vec3 rust_tone : source_color = vec3(0.32, 0.17, 0.09);
uniform float tex_scale = 0.14;
uniform float gain = 1.6;
uniform float colour : hint_range(0.0, 1.0) = 0.25;
uniform float normal_strength = 1.0;
uniform float leak : hint_range(0.0, 1.0) = 0.6;
uniform float rust : hint_range(0.0, 1.0) = 0.2;
uniform float seam = 0.0;
uniform float rough = 0.9;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D rime_map : filter_linear_mipmap, repeat_enable;
uniform vec3 rime_tone : source_color = vec3(0.60, 0.69, 0.74);
uniform float rime : hint_range(0.0, 1.0) = 0.45;
uniform float rime_glow = 0.0;
uniform bool moves_with_object = false;
global uniform vec3 world_drift;

varying vec3 at;
varying vec3 out_way;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p)) + 65536);
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2654435769u;
	h ^= h >> 15u;
	return float(h & 0xffffffu) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = moves_with_object ? VERTEX + vec3(7.3, 3.1, 5.7) : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - world_drift;
	out_way = moves_with_object ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(out_way);
	vec3 a = abs(n);
	vec3 side;
	vec3 up;
	vec2 p;
	bool flat_part = a.y > 0.72;
	if (flat_part) {
		side = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, 1.0);
		p = at.xz;
	} else if (a.x > a.z) {
		side = vec3(0.0, 0.0, 1.0);
		up = vec3(0.0, -1.0, 0.0);
		p = vec2(at.z, -at.y);
	} else {
		side = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, -1.0, 0.0);
		p = vec2(at.x, -at.y);
	}
	vec3 c = texture(tex_albedo, p * tex_scale).rgb;
	float grey = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(vec3(grey), c, colour) * tint * gain;
	float big = noise(p * 0.13 + 3.7);
	float mid = noise(p * 0.9);
	c *= 0.74 + 0.40 * big + 0.14 * (mid - 0.5);
	float run = flat_part ? noise(p * 0.45) : noise(vec2(p.x * 1.9, p.y * 0.10)) * (0.6 + 0.4 * noise(vec2(p.x * 7.0, p.y * 0.4)));
	float wet = leak * smoothstep(0.50, 0.80, run);
	c *= 1.0 - 0.42 * wet;
	float bleed = flat_part ? noise(p * 0.7 + 9.0) * mid * 1.5 : noise(vec2(p.x * 1.1 + 17.0, p.y * 0.17)) * (0.55 + 0.6 * mid);
	float ox = rust * smoothstep(0.50, 0.82, bleed);
	c = mix(c, rust_tone * (0.5 + grey), ox);
	float line = 0.0;
	if (seam > 0.0) {
		vec2 g = abs(fract(p / seam) - 0.5) * seam;
		line = 1.0 - smoothstep(0.015, 0.05, seam * 0.5 - max(g.x, g.y));
		c *= 1.0 - 0.5 * line;
	}
	vec4 fern = texture(rime_map, p * 0.11);
	vec4 fine = texture(rime_map, p * 0.31 + 0.4);
	float patch_ = noise(p * 0.21 + 31.0) * 0.62 + noise(p * 0.83 + 5.0) * 0.38;
	float low = flat_part ? 0.0 : 0.16 * noise(vec2(p.x * 0.35, 2.0));
	float grip = clamp(rime + low + (n.y > 0.72 ? 0.16 : 0.0), 0.0, 1.0);
	float cover = smoothstep(0.96 - grip, 1.44 - grip, patch_ * 0.86 + fern.b * 0.20 + fine.a * 0.16);
	float lace = max(fern.r, fine.g * 0.7) * smoothstep(0.86 - grip, 1.10 - grip, patch_);
	float ice_ = clamp(cover * (0.66 + 0.34 * fine.b) + lace * 0.55, 0.0, 1.0);
	c = mix(c, rime_tone * (0.66 + 0.26 * fine.b + 0.20 * big), ice_ * 0.66);
	vec3 t = texture(tex_normal, p * tex_scale).xyz * 2.0 - 1.0;
	vec3 bent = normalize(n * max(t.z, 0.2) + side * t.x * normal_strength + up * t.y * normal_strength);
	if (moves_with_object) {
		bent = normalize(MODEL_NORMAL_MATRIX * bent);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(rough - 0.42 * wet, 0.46, ice_ * 0.8), 0.2, 1.0);
	METALLIC = metal * (1.0 - ox);
	SPECULAR = 0.35 + 0.25 * wet;
}
