shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 day : source_color = vec3(0.72, 0.67, 0.52);
uniform vec3 amber : source_color = vec3(0.42, 0.25, 0.11);
uniform vec3 deep : source_color = vec3(0.16, 0.012, 0.014);
uniform vec3 wet : source_color = vec3(0.46, 0.055, 0.045);
uniform float cells = 5.6;
uniform float torn = 0.60;
uniform float seed_at = 0.0;

varying vec3 v_out;

vec4 facet(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return vec4(g, max(dot(q, normalize(r)), q.x), dot(floor((p - g) * vec2(2.0, 1.1547005) + 0.5), vec2(12.9898, 78.233)));
}

void vertex() {
	v_out = normalize(VERTEX);
	float front = smoothstep(-0.1, 0.9, -v_out.z);
	float fold = sin(v_out.x * 9.0 + seed_at) * sin(v_out.y * 7.0 + seed_at * 1.7);
	VERTEX *= 1.0 + 0.055 * fold * front;
	VERTEX.y -= 0.10 * front * (0.6 + v_out.y);
}

void fragment() {
	vec3 o = normalize(v_out);
	vec2 p = o.xy / (1.02 - o.z) * cells + seed_at;
	vec4 f = facet(p);
	float seed = fract(sin(f.w) * 43758.5453);
	float rim = step(0.425, f.z);
	float reach = length((p - f.xy - seed_at) / cells) - torn - (seed - 0.5) * 0.30;
	if (o.z < 0.0 && reach < 0.0 && (rim < 0.5 || reach < -0.13 - 0.12 * seed)) {
		discard;
	}
	float shade = TONES(CHUNK_TEX(skin_tex, o.xy * 0.42 + 0.3, 48.0), 5.0).r;
	float vein = step(abs(TONES(CHUNK_TEX(skin_tex, o.xy * 0.55, 40.0), 24.0).g - 0.5), 0.05);
	vec3 col;
	if (FRONT_FACING) {
		col = mix(amber, day, clamp(0.2 + 0.7 * shade, 0.0, 1.0)) * (0.62 + 0.45 * seed);
		col = mix(col, vec3(0.045, 0.016, 0.012), rim);
		float blood = smoothstep(0.13, 0.0, reach + (shade - 0.5) * 0.22) + 0.7 * step(0.62, shade) * smoothstep(0.0, -0.8, o.y);
		col = mix(col, mix(deep, wet, shade) * 0.8, clamp(blood, 0.0, 1.0) * 0.85);
		col = mix(col, wet * 0.6, vein * 0.6);
	} else {
		float far = smoothstep(-0.45, 0.85, o.z);
		col = mix(deep, wet, shade * 1.1) * mix(1.0, 0.16, far);
		col = mix(col, deep * 0.3, vein * 0.8);
		col = mix(col, col * 0.4, rim * (1.0 - far));
	}
	ALBEDO = col;
	NORMAL = FACET(normalize(NORMAL), 0.6);
	ROUGHNESS = 1.0;
}
