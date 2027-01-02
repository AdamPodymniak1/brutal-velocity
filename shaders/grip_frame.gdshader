shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 enamel : source_color = vec3(0.10, 0.52, 0.50);
uniform vec3 rust : source_color = vec3(0.32, 0.16, 0.08);
uniform sampler2D grime : source_color, filter_nearest_mipmap, repeat_enable;

void fragment() {
	vec2 at = floor(UV * 64.0) / 64.0;
	float a = texture(grime, at * 0.31).r;
	float b = texture(grime, at * 1.3 + 0.37).r;
	float chip = smoothstep(0.50, 0.58, a * 0.62 + b * 0.38);
	vec3 paint = enamel * (0.74 + 0.52 * b);
	ALBEDO = mix(paint, rust * (0.6 + 0.7 * b), chip);
	ROUGHNESS = mix(0.46, 0.92, chip);
	SPECULAR = mix(0.5, 0.15, chip);
}
