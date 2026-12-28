shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform float now = 0.0;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
	float age = max(0.0, now - info.y);
	VERTEX.xy *= info.z < 0.0 ? 0.12 + 0.88 * (1.0 - exp(-age * 3.0 / -info.z)) : 0.25 + 0.75 * smoothstep(0.0, 0.13, age);
}

void fragment() {
	float age = max(0.0, now - info.y);
	vec2 uv = UV;
	if (info.z > 0.0) {
		float col = floor(uv.x * 32.0);
		float h = fract(sin(col * 12.9898 + info.y * 3.17 + info.x) * 43758.5453);
		float len = info.z * smoothstep(0.45, 1.0, h) * (1.0 - exp(-age * 0.7));
		uv.y -= clamp(uv.y - 0.54, 0.0, len);
	}
	int cell = int(info.x + 0.5);
	vec4 t = texture(atlas, (vec2(float(cell % 4), float(cell / 4)) + clamp(uv, vec2(0.01), vec2(0.99))) * 0.25);
	if (t.a < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = info.w > 0.5 ? 0.16 : 0.95;
	SPECULAR = info.w > 0.5 ? 0.75 : 0.2;
}
