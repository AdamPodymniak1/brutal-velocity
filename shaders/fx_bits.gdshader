shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, skip_vertex_transform;

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;

varying flat float glow;

void vertex() {
	int code = int(INSTANCE_CUSTOM.x + 0.5);
	int cell = code % 32;
	int motion = code / 32;
	UV = (UV + vec2(float(cell % 8), float(cell / 8))) / vec2(8.0, 4.0);
	glow = motion == 4 ? 2.6 : 0.0;
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	if (motion == 1) {
		at += mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * VERTEX);
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0) + vec3(0.0, 0.0, 0.6));
	} else if (motion == 2 || motion == 4) {
		vec3 d = mat3(VIEW_MATRIX) * MODEL_MATRIX[1].xyz;
		vec3 side = cross(d, at);
		side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
		at += d * VERTEX.y + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) * 0.55;
		NORMAL = vec3(0.0, 0.4, 0.92);
	} else {
		at += vec3((mat3(MODEL_MATRIX) * VERTEX).xy, 0.0);
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 0.8, 0.0) + vec3(0.0, 0.0, 0.7));
	}
	VERTEX = at;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	if (t.a < 0.5) {
		discard;
	}
	ALBEDO = glow > 0.0 ? vec3(0.0) : t.rgb * COLOR.rgb;
	EMISSION = COLOR.rgb * glow;
	ROUGHNESS = 0.9;
}
