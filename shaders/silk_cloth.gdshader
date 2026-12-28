shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D skin_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.60, 0.54, 0.41);
uniform float sway = 1.0;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = COLOR.r * sway;
	VERTEX += NORMAL * loose * (sin(TIME * 0.9 + at.x * 0.23 + at.z * 0.31) * 0.55 + sin(TIME * 1.7 + at.y * 0.4) * 0.18);
}

void fragment() {
	float weave = texture(skin_tex, UV * vec2(1.2, 0.5)).b;
	float dirt = texture(skin_tex, UV * 0.35 + 0.2).g;
	ALBEDO = tint * (0.55 + 0.35 * weave + 0.35 * dirt);
	ROUGHNESS = 1.0;
	BACKLIGHT = tint * 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
