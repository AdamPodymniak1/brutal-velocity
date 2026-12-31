shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tone = vec4(1.0);
uniform float base_light = 0.035;
uniform float eye_glow = 1.5;
uniform bool flip = false;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	vec2 uv = flip ? vec2(1.0 - UV.x, UV.y) : UV;
	vec4 c = texture(tex, uv);
	if (c.a < 0.48) {
		discard;
	}
	float heat = c.r - c.b;
	float glow = smoothstep(0.42, 0.62, heat) * smoothstep(0.62, 0.86, c.r);
	NORMAL = normalize(vec3((UV.x - 0.5) * 1.1, 0.25, 1.0));
	ALBEDO = c.rgb * min(tone.rgb, vec3(1.4));
	ROUGHNESS = 0.8;
	float over = max(max(tone.r, max(tone.g, tone.b)) - 1.2, 0.0);
	EMISSION = c.rgb * base_light * tone.rgb + c.rgb * glow * eye_glow + c.rgb * over;
}
