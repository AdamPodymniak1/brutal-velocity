shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;

varying flat float frame;

void vertex() {
	float beat = floor(TIME * 15.0 + fract(dot(MODEL_MATRIX[3].xyz, vec3(0.013, 0.007, 0.011))) * 3.0);
	frame = COLOR.r > 0.5 ? 3.0 : mod(beat, 3.0);
}

void fragment() {
	vec4 fire = texture(sheet, vec2((frame + clamp(UV.x, 0.01, 0.99)) * 0.25, UV.y));
	if (fire.a < 0.5) {
		discard;
	}
	ALBEDO = fire.rgb;
}
