shader_type canvas_item;

uniform sampler2D skin_tex : filter_linear, repeat_enable;
uniform float amount = 0.0;
uniform float slide = 0.0;

void fragment() {
	vec2 at = UV - vec2(0.5);
	at.x *= 1.35;
	float edge = smoothstep(0.42, 0.80, length(at));
	float streak = texture(skin_tex, vec2(UV.x * 1.7, UV.y * 0.32 - slide * 0.10)).g;
	float blot = texture(skin_tex, vec2(UV.x * 0.9, UV.y * 0.6 - slide * 0.05)).b;
	float k = streak * 0.55 + blot * 0.6 + edge * 0.75 - 0.92 + (amount - 1.0) * 0.55;
	float a = smoothstep(0.0, 0.10, k) * step(0.001, edge);
	COLOR = vec4(mix(vec3(0.24, 0.01, 0.012), vec3(0.08, 0.0, 0.004), smoothstep(0.08, 0.3, k)), a * 0.86 * smoothstep(0.0, 0.15, amount));
}
