shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 deep : source_color = vec3(0.15, 0.016, 0.018);
uniform vec3 wet : source_color = vec3(0.36, 0.066, 0.052);
uniform vec3 fat : source_color = vec3(0.56, 0.40, 0.24);
uniform vec3 tread : source_color = vec3(0.34, 0.215, 0.165);
uniform float size = 0.085;
uniform float glow = 0.07;
uniform float beat_pace = 5.4;
uniform float grown = 1.0;

varying vec3 v_at;
varying vec3 v_up;

void vertex() {
	v_at = VERTEX;
	v_up = NORMAL;
}

void fragment() {
	vec3 n0 = normalize(v_up);
	vec3 w = step(vec3(max(max(abs(n0.x), abs(n0.y)), abs(n0.z))), abs(n0));
	vec2 flat_at = w.y > 0.5 ? v_at.xz : (w.x > 0.5 ? v_at.zy : v_at.xy);
	vec2 at = CHUNK(flat_at, 7.0);
	vec2 gx = dFdx(flat_at);
	vec2 gy = dFdy(flat_at);
	vec4 a = textureGrad(skin_tex, at * size, gx * size, gy * size);
	vec4 b = textureGrad(skin_tex, at * size * 2.3 + 0.4, gx * size * 2.3, gy * size * 2.3);
	vec4 c = textureGrad(skin_tex, at * size * 0.23 + 0.7, gx * size * 0.23, gy * size * 0.23);
	a = TONES(a, 6.0);
	b = TONES(b, 5.0);
	float under = COLOR.g;
	float vein = step(abs(c.g - 0.5), 0.016) * step(0.52, c.r);
	float fine = smoothstep(0.10, 0.02, abs(a.g - 0.5)) * 0.7;
	vec3 col = mix(deep, wet, a.r * 0.75 + b.r * 0.4);
	col = mix(col, deep * 0.35, fine);
	col = mix(col, fat * (0.6 + 0.6 * b.r), step(0.70, c.b * 0.6 + a.g * 0.25 + b.g * 0.15) * 0.30);
	col = mix(col, tread * (0.55 + 0.75 * b.r) * (0.75 + 0.4 * a.g), under * 0.80);
	vec3 n = FACET(normalize(NORMAL), 0.8);
	float run = v_at.z * 0.07 + v_at.x * 0.03 + TIME * beat_pace;
	float pulse = pow(max(sin(run), 0.0), 8.0) + 0.6 * pow(max(sin(run - 0.7), 0.0), 8.0);
	col *= mix(1.0, 0.42, COLOR.r);
	ALBEDO = mix(col, vec3(0.26, 0.022, 0.034), vein * 0.5);
	EMISSION = wet * glow * (0.4 + 0.6 * a.r) * (1.0 - COLOR.r * 0.7) + vec3(0.42, 0.045, 0.040) * vein * (0.01 + 0.16 * pulse);
	ROUGHNESS = 1.0;
	NORMAL = n;
}
