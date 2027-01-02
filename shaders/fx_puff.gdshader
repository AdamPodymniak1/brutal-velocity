shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D lumps : source_color, filter_nearest, repeat_disable;
uniform sampler2D blast : source_color, filter_nearest, repeat_disable;
uniform float grid = 22.0;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz) * smoothstep(0.7, 2.4, -at.z);
	VERTEX = at + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float age = info.x;
	int kind = int(info.z + 0.5);
	int cell = int(info.y + 0.5);
	vec2 spot = UV;
	if ((cell & 4) != 0) {
		spot.x = 1.0 - spot.x;
	}
	if (kind == 1) {
		float frame = min(floor(age * 4.0), 3.0);
		vec4 fire = texture(blast, vec2((frame + spot.x) * 0.25, spot.y));
		if (fire.a < 0.5) {
			discard;
		}
		ALBEDO = fire.rgb;
	} else {
		vec2 px = (floor(spot * grid) + 0.5) / grid;
		float body = min(1.0, texture(lumps, (px + vec2(float(cell & 1), float((cell >> 1) & 1))) * 0.5).a * 1.7);
		if (body < mix(0.20, 0.86, age * age)) {
			discard;
		}
		float tone = floor(clamp(body * 0.62 + (0.62 - px.y) * 0.72 + 0.10, 0.0, 0.99) * 4.0) / 3.0;
		vec3 col = mix(vec3(0.016, 0.018, 0.022), vec3(0.150, 0.152, 0.158), tone) * info.w * mix(1.15, 0.72, age);
		if (kind == 0) {
			if (age < 0.09) {
				col = mix(vec3(0.86, 0.30, 0.06), vec3(1.0, 0.86, 0.48), tone);
			} else if (age < 0.20) {
				col = mix(vec3(0.24, 0.075, 0.030), vec3(0.74, 0.27, 0.07), tone);
			} else if (age < 0.34) {
				col = mix(col, vec3(0.105, 0.058, 0.034) * (0.5 + tone), 0.65);
			}
		}
		ALBEDO = col;
	}
}
