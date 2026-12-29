shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.095, 0.085, 0.087);
uniform vec3 glint_color : source_color = vec3(0.235, 0.225, 0.215);
uniform vec3 crease_color : source_color = vec3(0.165, 0.048, 0.042);

varying vec3 v_at;
varying vec3 v_up;

void vertex() {
	v_at = VERTEX;
	v_up = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(v_up)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 flat_at = w.y > max(w.x, w.z) ? v_at.xz : (w.x > w.z ? v_at.zy : v_at.xy);
	vec4 s = TONES(CHUNK_TEX(skin_tex, flat_at * 0.13, 40.0), 6.0);
	vec4 f = TONES(CHUNK_TEX(skin_tex, flat_at * 0.47, 11.0), 5.0);
	float h = s.r * 0.7 + f.r * 0.3;
	float wrinkle = smoothstep(0.34, 0.10, h);
	ALBEDO = mix(skin_color * (0.5 + 1.2 * s.g), crease_color * 0.7, wrinkle * 0.7);
	ALBEDO = mix(ALBEDO, glint_color * (0.6 + 0.6 * f.g), step(0.57, s.r * 0.6 + f.r * 0.4) * 0.45);
	NORMAL = FACET(normalize(NORMAL), 0.75);
	ROUGHNESS = 1.0;
}
