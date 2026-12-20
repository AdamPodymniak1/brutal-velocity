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

	float warp_amt = smoothstep(0.48, 1.35, speed_norm) * 0.058 + slide_factor * smoothstep(0.45, 0.9, speed_norm) * 0.02 + slam_factor * 0.032;
	vec2 warped_uv = center + delta * (1.0 - warp_amt * dist * dist);

	float ring_mask = 0.0;
	if (shockwave_strength > 0.001 && shockwave_progress < 0.999) {
		float ring_radius = shockwave_progress * 1.15;
		float ring_width = mix(0.075, 0.028, shockwave_progress);
		float ring_delta = abs(dist - ring_radius);
		ring_mask = smoothstep(ring_width, 0.0, ring_delta) * (1.0 - shockwave_progress) * shockwave_strength;
		warped_uv -= dir * ring_mask * 0.022;
	}

	float edge_weight = pow(clamp(dist * 1.38, 0.0, 1.35), 2.15);
	float speed_ca = smoothstep(0.48, 1.30, speed_norm) * 0.0135;
	float total_ca = (speed_ca + aberration_spike * 0.014 + damage_flash * 0.011 + ring_mask * 0.016 + slide_factor * smoothstep(0.45, 0.9, speed_norm) * 0.0035 + slam_factor * 0.0065) * edge_weight;

	vec2 ca_vec = normalize(dir + motion_bias * 0.35 + vec2(0.0001)) * total_ca;

	vec2 uv_r = clamp(warped_uv + ca_vec * 1.15, vec2(0.001), vec2(0.999));
	vec2 uv_g = clamp(warped_uv + ca_vec * 0.15, vec2(0.001), vec2(0.999));
	vec2 uv_b = clamp(warped_uv - ca_vec * 1.05, vec2(0.001), vec2(0.999));

	vec3 col;
	col.r = texture(screen_texture, uv_r).r;
	col.g = texture(screen_texture, uv_g).g;
	col.b = texture(screen_texture, uv_b).b;

	if (ring_mask > 0.005) {
		col += vec3(0.28, 0.72, 1.0) * ring_mask * 0.24;
	}

	float speed_streak = smoothstep(0.64, 1.28, speed_norm);
	float slide_streak = slide_factor * smoothstep(0.56, 0.95, speed_norm) * 0.25;
	float slam_streak = smoothstep(0.35, 1.05, slam_factor) * 0.42;
	float streak_drive = clamp(speed_streak + slide_streak + slam_streak, 0.0, 1.25);
	if (streak_drive > 0.01) {
		float angle = atan(delta_aspect.y, delta_aspect.x);
		float spoke_coord = angle * 26.0;
		float time_scroll = TIME * (7.5 + speed_norm * 14.0);

		float n1 = value_noise_1d(spoke_coord + floor(time_scroll * 0.45) * 17.3);
		float n2 = value_noise_1d(spoke_coord * 2.15 - floor(time_scroll * 0.7) * 9.7);
		float streak_sharp = pow(clamp(n1 * 0.65 + n2 * 0.55, 0.0, 1.0), 5.5);

		float radial_pulse = sin(dist * 24.0 - time_scroll * 2.2 + n1 * 6.2831) * 0.5 + 0.5;
		float radial_mask = smoothstep(0.42 - min(speed_norm, 1.0) * 0.10, 0.92, dist);

		float slide_bottom_boost = 1.0 + slide_factor * smoothstep(0.45, 0.95, uv.y) * 0.75;

		float streak_alpha = streak_sharp * (0.45 + 0.55 * radial_pulse) * radial_mask * streak_drive * 0.42 * slide_bottom_boost;
		vec3 streak_col = mix(vec3(0.88, 0.93, 1.0), flow_tint, clamp(flow_factor * 0.65, 0.0, 0.8));
		col = mix(col, col + streak_col, clamp(streak_alpha, 0.0, 0.55));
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

	float grain = (fract(sin(dot(uv * vec2(1280.0, 720.0) + TIME * 13.7, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.014;
	col += grain;

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
