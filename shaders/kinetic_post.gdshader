shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float speed_norm : hint_range(0.0, 1.5) = 0.0;
uniform float heavy_factor : hint_range(0.0, 1.0) = 0.0;
uniform float flow_factor : hint_range(0.0, 1.0) = 0.0;
uniform float slide_factor : hint_range(0.0, 1.0) = 0.0;
uniform float slam_factor : hint_range(0.0, 1.5) = 0.0;
uniform float wall_side : hint_range(-1.0, 1.0) = 0.0;
uniform float wall_cap_drag : hint_range(0.0, 1.0) = 0.0;
uniform vec2 motion_bias = vec2(0.0, 0.0);

uniform float shockwave_progress : hint_range(0.0, 1.0) = 1.0;
uniform float shockwave_strength : hint_range(0.0, 1.0) = 0.0;
uniform float aberration_spike : hint_range(0.0, 1.0) = 0.0;
uniform float accel_burst : hint_range(0.0, 1.5) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float heal_flash : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_factor : hint_range(0.0, 1.0) = 0.0;

uniform vec3 flow_tint : source_color = vec3(0.18, 0.85, 1.0);
uniform vec3 cap_warn_tint : source_color = vec3(1.0, 0.34, 0.14);
uniform vec3 heavy_tint : source_color = vec3(0.12, 0.10, 0.09);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float value_noise_1d(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), u);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);

	vec2 center = vec2(0.5, 0.5) + motion_bias * 0.035 + vec2(0.0, slide_factor * 0.045 - slam_factor * 0.05);
	vec2 delta = uv - center;
	vec2 delta_aspect = delta * aspect;
	float dist = length(delta_aspect);
	vec2 dir = dist > 0.0001 ? (delta / max(length(delta), 0.0001)) : vec2(0.0);

	float warp_amt = smoothstep(0.38, 1.30, speed_norm) * 0.058 + accel_burst * 0.022 + slide_factor * smoothstep(0.40, 0.90, speed_norm) * 0.022 + slam_factor * 0.030;
	vec2 warped_uv = center + delta * (1.0 - warp_amt * dist * dist);

	float edge_weight = pow(clamp(dist * 1.38, 0.0, 1.35), 2.15);
	float speed_ca = smoothstep(0.42, 1.28, speed_norm) * 0.0125 + accel_burst * 0.0050;
	float total_ca = (speed_ca + aberration_spike * 0.014 + damage_flash * 0.011 + slide_factor * smoothstep(0.40, 0.90, speed_norm) * 0.0038 + slam_factor * 0.0065) * edge_weight;

	vec2 ca_vec = normalize(dir + motion_bias * 0.35 + vec2(0.0001)) * total_ca;

	vec2 uv_r = clamp(warped_uv + ca_vec * 1.15, vec2(0.001), vec2(0.999));
	vec2 uv_g = clamp(warped_uv + ca_vec * 0.15, vec2(0.001), vec2(0.999));
	vec2 uv_b = clamp(warped_uv - ca_vec * 1.05, vec2(0.001), vec2(0.999));

	vec3 col;
	col.r = texture(screen_texture, uv_r).r;
	col.g = texture(screen_texture, uv_g).g;
	col.b = texture(screen_texture, uv_b).b;

	float blur_drive = smoothstep(0.45, 1.28, speed_norm) * 0.0105 + accel_burst * 0.0065 + slide_factor * 0.0035 + slam_factor * 0.0060;
	float blur_mask = smoothstep(0.44, 1.05, dist);
	float blur_amt = blur_drive * blur_mask;
	if (blur_amt > 0.0007) {
		vec2 b_step = dir * blur_amt;
		vec3 blur_acc = col * 0.40;
		blur_acc += texture(screen_texture, clamp(warped_uv - b_step * 0.65, vec2(0.001), vec2(0.999))).rgb * 0.24;
		blur_acc += texture(screen_texture, clamp(warped_uv - b_step * 1.35, vec2(0.001), vec2(0.999))).rgb * 0.16;
		blur_acc += texture(screen_texture, clamp(warped_uv - b_step * 2.10, vec2(0.001), vec2(0.999))).rgb * 0.12;
		blur_acc += texture(screen_texture, clamp(warped_uv - b_step * 2.85, vec2(0.001), vec2(0.999))).rgb * 0.08;
		col = blur_acc;
	}

	float speed_streak = smoothstep(0.36, 1.12, speed_norm) * 0.95 + accel_burst * 0.75;
	float slide_streak = slide_factor * smoothstep(0.30, 0.85, speed_norm) * 0.45;
	float slam_streak = smoothstep(0.24, 1.00, slam_factor) * 0.65;
	float streak_drive = clamp(speed_streak + slide_streak + slam_streak, 0.0, 1.55);
	if (streak_drive > 0.01 && dist > 0.20) {
		float angle = atan(delta_aspect.y, delta_aspect.x);
		float a_norm = (angle + 3.14159265) / 6.2831853;

		float cell_a = floor(a_norm * 44.0);
		float f_a = abs(fract(a_norm * 44.0) - 0.5) * 2.0;
		float rnd_a = hash11(cell_a * 13.7 + 2.1);
		float drift_a = sin(TIME * (6.5 + rnd_a * 7.0) + rnd_a * 41.0) * 0.5 + 0.5;
		float reach_a = mix(0.68, 0.31, clamp(streak_drive * 0.72, 0.0, 1.0)) + (1.0 - drift_a) * 0.22;
		float len_a = smoothstep(reach_a, reach_a + 0.34, dist);
		float width_a = mix(0.05, 0.26, len_a);
		float line_a = (1.0 - smoothstep(width_a * 0.35, width_a, f_a)) * len_a * (0.45 + 0.55 * drift_a);
		float halo_a = (1.0 - smoothstep(width_a * 0.8, width_a * 2.1, f_a)) * len_a * 0.55;

		float cell_b = floor(a_norm * 78.0 + 0.37);
		float f_b = abs(fract(a_norm * 78.0 + 0.37) - 0.5) * 2.0;
		float rnd_b = hash11(cell_b * 29.3 + 5.9);
		float drift_b = sin(TIME * (10.0 + rnd_b * 9.0) - rnd_b * 53.0) * 0.5 + 0.5;
		float reach_b = mix(0.74, 0.37, clamp(streak_drive * 0.75, 0.0, 1.0)) + (1.0 - drift_b) * 0.24;
		float len_b = smoothstep(reach_b, reach_b + 0.28, dist);
		float width_b = mix(0.04, 0.20, len_b);
		float line_b = (1.0 - smoothstep(width_b * 0.30, width_b, f_b)) * len_b * (0.35 + 0.65 * drift_b);
		float halo_b = (1.0 - smoothstep(width_b * 0.75, width_b * 1.9, f_b)) * len_b * 0.45;

		float slide_bottom_boost = 1.0 + slide_factor * smoothstep(0.42, 0.95, uv.y) * 0.60;
		float dark_mask = clamp((halo_a * 0.65 + halo_b * 0.45) * streak_drive * 0.55, 0.0, 0.48);
		float core_mask = clamp((line_a * 0.82 + line_b * 0.56) * streak_drive * 0.88 * slide_bottom_boost, 0.0, 0.86);

		col = mix(col, col * vec3(0.28, 0.32, 0.36), dark_mask);
		vec3 streak_col = mix(vec3(0.95, 0.97, 0.98), mix(vec3(0.95, 0.97, 0.98), flow_tint, 0.42), clamp(flow_factor, 0.0, 1.0));
		col = mix(col, streak_col, core_mask);
	}

	float vig_radius = smoothstep(0.38, 1.08, dist);
	float heavy_vig = heavy_factor * 0.32 * vig_radius;
	col = mix(col, col * heavy_tint, heavy_vig);

	float overdrive = smoothstep(0.65, 1.25, speed_norm);
	col += flow_tint * (overdrive * 0.085 + slam_factor * 0.06) * pow(vig_radius, 2.3);

	float contrast_boost = 1.0 + flow_factor * 0.05 + overdrive * 0.04;
	col = (col - 0.5) * contrast_boost + 0.5;

	if (abs(wall_side) > 0.05) {
		float side_edge = wall_side < 0.0 ? (1.0 - smoothstep(0.0, 0.24, uv.x)) : smoothstep(0.76, 1.0, uv.x);
		side_edge *= abs(wall_side);

		float pulse = 0.75 + 0.25 * sin(TIME * (10.0 + wall_cap_drag * 12.0));
		vec3 wall_glow_col = mix(flow_tint * 0.65, cap_warn_tint, wall_cap_drag);
		float wall_glow_amt = side_edge * (0.10 + wall_cap_drag * 0.34 * pulse);
		col += wall_glow_col * wall_glow_amt;
	}

	float dmg_edge = pow(smoothstep(0.32, 1.05, dist), 1.85);
	if (low_hp_factor > 0.005) {
		float hb_freq = mix(3.4, 7.2, low_hp_factor);
		float hb_pulse = 0.55 + 0.45 * sin(TIME * hb_freq);
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma), low_hp_factor * dmg_edge * 0.36);
		float low_vig = low_hp_factor * (0.20 + 0.22 * hb_pulse) * dmg_edge;
		col = mix(col, vec3(0.62, 0.04, 0.06), clamp(low_vig, 0.0, 0.48));
	}
	if (damage_flash > 0.005) {
		float hit_vig = damage_flash * 0.56 * dmg_edge;
		col = mix(col, vec3(0.95, 0.08, 0.10), clamp(hit_vig, 0.0, 0.58));
		col += vec3(0.16, 0.01, 0.01) * damage_flash * (1.0 - dmg_edge) * 0.35;
	}
	if (heal_flash > 0.005) {
		float heal_vig = heal_flash * 0.20 * pow(smoothstep(0.45, 1.08, dist), 2.1);
		col += vec3(0.14, 0.95, 0.55) * heal_vig;
	}

	float film_luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(film_luma), col, 0.94);
	col = (col - 0.5) * 1.04 + 0.5;

	float grain = (fract(sin(dot(uv * vec2(1280.0, 720.0) + TIME * 13.7, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.012;
	col += grain;

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
