shader_type canvas_item;

uniform sampler2D ferns : filter_nearest, repeat_disable;
uniform float cold : hint_range(0.0, 1.0) = 0.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;
uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform vec3 deep : source_color = vec3(0.42, 0.56, 0.66);
uniform vec3 pale : source_color = vec3(0.90, 0.96, 0.99);

void fragment() {
	vec2 cells = vec2(480.0, 270.0);
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	vec4 leaf = texture(ferns, uv);
	float reach = max(cold * 0.60, shut * 1.15);
	float grown = clamp((reach - leaf.r) * 9.0, 0.0, 1.0);
	float rime = grown * (0.42 + 0.50 * leaf.g) * mix(0.80, 1.0, shut);
	vec2 off = (uv - 0.5) * vec2(1.18, 1.0);
	float rim = smoothstep(0.30, 0.78, length(off));
	float haze = rim * (cold * 0.30 + beat * cold * 0.22);
	vec3 tone = mix(deep, pale, clamp(leaf.g * 0.9 + shut * 0.2, 0.0, 1.0));
	vec3 mist = mix(vec3(0.60, 0.70, 0.78), vec3(0.16, 0.24, 0.32), beat);
	float all_ = rime + haze * (1.0 - rime);
	COLOR = vec4((tone * rime + mist * haze * (1.0 - rime)) / max(all_, 0.0001), clamp(all_, 0.0, 1.0));
}
