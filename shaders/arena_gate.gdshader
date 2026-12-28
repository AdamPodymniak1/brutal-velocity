shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;

uniform vec3 gate_color : source_color = vec3(0.30, 0.25, 0.21);
uniform vec3 accent_color : source_color = vec3(0.66, 0.50, 0.20);
uniform float proximity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 gate_size = vec2(18.0, 16.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float drop = smoothstep(0.0, 0.75, proximity);
	float lip = 1.0 - drop;
	float from_floor = 1.0 - UV.y;
	if (drop <= 0.005 || from_floor < lip) {
		discard;
	}
	vec2 m = floor(vec2(UV.x * gate_size.x, (from_floor - lip) * gate_size.y) * 24.0) / 24.0;
	float bottom = 1.0 - step(0.55, m.y);
	float bar_x = 1.0 - step(0.10, fract(m.x / 0.62) * 0.62);
	float bar_y = 1.0 - step(0.08, fract(m.y / 0.46 + 0.5 * step(0.5, fract(m.x / 1.24))) * 0.46);
	if (max(bottom, max(bar_x, bar_y)) < 0.5) {
		discard;
	}
	float grime = hash21(floor(m * 6.0));
	vec3 col = mix(gate_color, vec3(0.34, 0.17, 0.10), step(0.62, grime) * 0.6) * (0.80 + 0.30 * grime);
	float stripe = step(0.5, fract((m.x + m.y) * 0.9));
	ALBEDO = mix(col, mix(vec3(0.09, 0.085, 0.08), accent_color * (0.75 + 0.25 * grime), stripe), bottom);
	ROUGHNESS = 0.82;
	METALLIC = 0.35;
}
