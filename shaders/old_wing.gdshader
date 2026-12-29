shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

global uniform vec3 player_world_pos;

uniform sampler2D vein_tex : filter_nearest, repeat_enable;
uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 vein_color : source_color = vec3(0.060, 0.044, 0.038);
uniform vec3 film_color : source_color = vec3(0.56, 0.58, 0.56);
uniform vec3 stain_color : source_color = vec3(0.34, 0.24, 0.17);
uniform float beat = 0.0;
uniform float swing = 0.52;
uniform float rest = 0.10;
uniform float limp = 0.0;
instance uniform float phase = 0.0;
instance uniform float age = 0.0;

varying float v_bone;
varying float v_edge;

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[q.y * 4 + q.x] / 16.0;
}

void vertex() {
	float u = VERTEX.x;
	float ph = beat + phase;
	float a = mix(rest + swing * sin(ph - 0.55 * u), -1.05 - 0.12 * sin(ph * 0.2), limp);
	float bow = mix(0.24 * swing * cos(ph - 0.4) * u * u, -0.25 * u * u, limp);
	float twist = 0.62 * swing * cos(ph - 0.8 * u) * smoothstep(0.0, 0.45, u) * (1.0 - limp);
	float z = VERTEX.z;
	float y = VERTEX.y + bow * u - z * sin(twist);
	z *= cos(twist);
	VERTEX = vec3(u * cos(a) - y * sin(a), u * sin(a) + y * cos(a), z);
	NORMAL = normalize(vec3(-sin(a), cos(a) * NORMAL.y, NORMAL.z + sin(twist)));
	v_bone = COLOR.g;
	v_edge = COLOR.r;
}

void fragment() {
	vec2 uv = vec2(UV.x, UV.y);
	vec4 v = CHUNK_TEX(vein_tex, uv, 160.0);
	vec4 s = TONES(CHUNK_TEX(skin_tex, uv * vec2(9.0, 3.0), 24.0), 5.0);
	float vein = smoothstep(0.38, 0.62, v.r);
	float torn = step(0.80 - 0.10 * age, v.g) * step(0.50, v.b) * step(0.25, uv.x) * step(0.35, v_edge);
	float frayed = step(0.985 - 0.16 * smoothstep(0.42, 0.72, v.b) * (0.4 + age), v_edge);
	vec2 mark = (uv - vec2(0.845, 0.115)) / vec2(0.040, 0.075);
	float spot = 1.0 - smoothstep(0.85, 1.0, length(mark));
	float pupil = 1.0 - step(0.42, length(mark));
	if (v_bone < 0.5) {
		if (frayed > 0.5 || torn * (1.0 - vein) > 0.5) {
			discard;
		}
		float seen = 0.30 + 0.34 * v.b + 0.10 * v.g;
		if (max(vein, spot) < 0.5 && bayer(FRAGCOORD.xy) > seen) {
			discard;
		}
	}
	vec3 film = mix(film_color, stain_color, smoothstep(0.45, 0.75, v.b) * 0.7) * (0.72 + 0.4 * v.g);
	vec3 col = mix(film, vein_color * (0.7 + 0.8 * s.g), max(vein, v_bone));
	col = mix(col, vec3(0.64, 0.62, 0.52) * (0.7 + 0.4 * s.g), spot);
	col = mix(col, vec3(0.025, 0.022, 0.024), pupil);
	ALBEDO = col;
	EMISSION = film * 0.05 * (1.0 - vein) * (1.0 - v_bone);
	ROUGHNESS = 1.0;
	NORMAL = FACET(FRONT_FACING ? NORMAL : -NORMAL, 0.6);
}
