shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 grey : source_color = vec3(0.60, 0.43, 0.38);
uniform vec3 cleft : source_color = vec3(0.17, 0.030, 0.034);
uniform vec3 spark : source_color = vec3(0.86, 0.90, 0.72);
uniform float swell = 0.02;
uniform float pace = 2.4;
uniform float nerves = 1.0;

varying float v_cleft;
varying vec3 v_at;

void vertex() {
	v_cleft = COLOR.r;
	v_at = VERTEX;
	VERTEX += NORMAL * swell * (sin(TIME * pace + VERTEX.z * 2.0) + 0.4 * sin(TIME * pace * 2.3 + VERTEX.y * 3.0));
}

void fragment() {
	vec4 a = TONES(CHUNK_TEX(skin_tex, UV * 1.3, 72.0), 6.0);
	vec4 b = TONES(CHUNK_TEX(skin_tex, UV * 5.0 + 0.3, 20.0), 5.0);
	vec3 col = mix(grey * (0.65 + 0.5 * a.g), cleft, v_cleft);
	float vessel = step(abs(a.g - 0.5), 0.02) * (1.0 - v_cleft);
	col = mix(col, vec3(0.42, 0.045, 0.040), vessel * 0.9);
	float run = sin(v_at.x * 5.0 + sin(v_at.y * 4.0 + TIME * 1.7) * 2.0 + v_at.z * 6.0 - TIME * 9.0);
	float jolt = smoothstep(0.93, 1.0, run) * step(0.35, b.r) * nerves;
	ALBEDO = col;
	EMISSION = spark * jolt * v_cleft * 2.4 + col * 0.05;
	NORMAL = FACET(normalize(NORMAL), 0.7);
	ROUGHNESS = 1.0;
}
