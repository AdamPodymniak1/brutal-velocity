shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D tex_albedo : source_color, filter_nearest, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float spin_angle = 0.0;
uniform float alpha_cutoff = 0.45;

void vertex() {
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sx.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sx.z, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float c = cos(spin_angle);
	float s = sin(spin_angle);
	vec2 rot_uv = vec2(centered.x * c - centered.y * s, centered.x * s + centered.y * c) + vec2(0.5);
	if (rot_uv.x < 0.0 || rot_uv.x > 1.0 || rot_uv.y < 0.0 || rot_uv.y > 1.0) {
		discard;
	}
	vec4 tex = texture(tex_albedo, rot_uv);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	ALBEDO = tex.rgb * tint_color.rgb;
	ALPHA = 1.0;
}
