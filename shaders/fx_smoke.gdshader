shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, vertex_lighting, specular_disabled, skip_vertex_transform, shadows_disabled;

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;

void vertex() {
	int cell = int(INSTANCE_CUSTOM.x + 0.5) % 4;
	UV = (UV + vec2(float(cell % 2), float(cell / 2))) * 0.5;
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	COLOR.a *= smoothstep(0.8, 3.2, -at.z);
	VERTEX = at + vec3((mat3(MODEL_MATRIX) * VERTEX).xy, 0.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 0.8, 0.0) + vec3(0.0, 0.0, 0.6));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = min(1.0, texture(atlas, UV).a * 1.7) * COLOR.a;
	ROUGHNESS = 1.0;
}
