shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D skin : source_color, filter_nearest_mipmap, repeat_enable;
uniform float glow = 0.02;
varying vec3 local;

void vertex() {
	local = NORMAL;
	VERTEX += NORMAL * 0.07 * (sin(VERTEX.x * 6.0 + TIME * 3.1) + sin(VERTEX.y * 7.0 - TIME * 2.3) + sin(VERTEX.z * 5.0 + TIME * 4.0));
}

void fragment() {
	vec2 at = vec2(atan(local.x, local.z) / 6.2832 * 6.0, local.y * 2.0);
	vec3 col = texture(skin, floor(at * 32.0) / 32.0).rgb;
	float fold = 0.5 + 0.5 * sin(local.x * 17.0 + sin(local.y * 11.0) * 2.0);
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = col * mix(0.02, 0.09, fold) * mix(0.12, 1.0, rim * rim) * vec3(1.0, 0.66, 0.60);
	EMISSION = ALBEDO * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
