shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 deep : source_color = vec3(0.16, 0.012, 0.014);
uniform vec3 wet : source_color = vec3(0.46, 0.055, 0.045);
uniform vec3 fat : source_color = vec3(0.50, 0.33, 0.17);
uniform vec2 tile = vec2(3.0, 3.0);
uniform float flow = 0.0;
uniform float glow = 0.0;
uniform float murk = 0.0;

varying float v_deep;

void vertex() {
	v_deep = smoothstep(-9.5, 1.0, VERTEX.z);
}

void fragment() {
	vec2 uv = UV * tile + vec2(0.0, flow);
	vec4 a = TONES(CHUNK_TEX(skin_tex, uv, 64.0), 6.0);
	vec4 b = TONES(CHUNK_TEX(skin_tex, uv * 2.7 + 0.4, 24.0), 5.0);
	float vein = smoothstep(0.10, 0.02, abs(a.g - 0.5)) * 0.8;
	vec3 col = mix(deep, wet, a.r * 0.8 + b.r * 0.35);
	col = mix(col, deep * 0.35, vein);
	col = mix(col, fat, smoothstep(0.70, 0.86, b.g) * 0.55);
	col *= mix(1.0, 0.45, COLOR.r) * mix(1.0, 0.02, murk * v_deep);
	ALBEDO = col;
	EMISSION = col * glow * (0.6 + 0.4 * a.r);
	ROUGHNESS = 1.0;
	NORMAL = FACET(FRONT_FACING ? NORMAL : -NORMAL, 0.7);
}
