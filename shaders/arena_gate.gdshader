shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec3 gate_color : source_color = vec3(0.86, 0.16, 0.14);
uniform vec3 accent_color : source_color = vec3(1.0, 0.42, 0.24);
uniform float proximity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 gate_size = vec2(18.0, 16.0);
global uniform vec3 player_world_pos;

varying vec3 v_world_pos;
varying vec2 v_uv;

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[idx] + 0.5) / 16.0;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
}

void fragment() {
	if (proximity <= 0.005) {
		discard;
	}

	vec2 m_pos = v_uv * gate_size;
	vec2 q_pos = floor(m_pos * 12.0) / 12.0;

	float dist_player = length(v_world_pos - (player_world_pos + vec3(0.0, 1.1, 0.0)));
	float local_flare = 1.0 - smoothstep(4.0, 22.0, dist_player);

	float h_bar_f = abs(fract(q_pos.y * 0.55) - 0.5);
	float h_bar = 1.0 - smoothstep(0.06, 0.13, h_bar_f);
	float v_grille_f = abs(fract(q_pos.x * 0.85) - 0.5);
	float v_grille = (1.0 - smoothstep(0.04, 0.09, v_grille_f)) * 0.55;

	float border_y = 1.0 - smoothstep(0.0, 0.10, min(v_uv.y, 1.0 - v_uv.y));
	float border_x = 1.0 - smoothstep(0.0, 0.06, min(v_uv.x, 1.0 - v_uv.x));
	float diag_stripe = step(0.5, fract((q_pos.x + q_pos.y) * 0.72 - TIME * 0.45));
	float hazard_band = border_y * (0.45 + 0.55 * diag_stripe);

	float scan = 0.5 + 0.5 * sin(q_pos.y * 14.0 - TIME * 6.5);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.8);

	float structure = max(max(h_bar, v_grille), max(hazard_band, border_x * 0.85));
	float field_fill = 0.22 + 0.14 * scan + local_flare * 0.26;
	float base_alpha = clamp(max(structure * 0.92, field_fill), 0.0, 1.0);

	float reveal = clamp(proximity * 0.92 + local_flare * 0.42 * smoothstep(0.02, 0.35, proximity), 0.0, 1.0);
	float final_alpha = base_alpha * reveal;

	if (final_alpha < 0.05) {
		discard;
	}
	if (final_alpha < 0.96) {
		if (bayer4(floor(FRAGCOORD.xy * 0.5)) > final_alpha) {
			discard;
		}
	}

	vec3 col = mix(gate_color * 0.65, gate_color * 1.25, structure);
	col = mix(col, accent_color * 1.35, clamp(h_bar * 0.45 + hazard_band * 0.35 + local_flare * 0.45, 0.0, 1.0));
	ALBEDO = col * pulse;
}
