shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;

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
uniform float death_burst : hint_range(0.0, 1.0) = 0.0;
uniform float speed_fx_scale : hint_range(0.0, 1.0) = 1.0;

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

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ridge_vein(vec2 p) {
	float n = noise2d(p);
	float r = 1.0 - abs(n * 2.0 - 1.0);
	return pow(clamp(r, 0.0, 1.0), 5.5);
}

float screen_edge_veins(vec2 uv, vec2 aspect, float amt, float pulse_t) {
	vec2 psx_v = floor(uv * vec2(480.0, 270.0)) / vec2(480.0, 270.0);
	vec2 d = (psx_v - vec2(0.5)) * aspect;
	float rad = length(d);
	float edge_x = min(psx_v.x, 1.0 - psx_v.x);
	float edge_y = min(psx_v.y, 1.0 - psx_v.y);
	float border_d = min(edge_x * aspect.x, edge_y);
	float reach = mix(0.08, 0.42, amt);
	float edge_mask = 1.0 - smoothstep(reach * 0.15, reach, border_d);
	edge_mask = max(edge_mask, smoothstep(mix(0.88, 0.34, amt), 1.05, rad));
	if (edge_mask <= 0.01) {
		return 0.0;
	}
	float ang = atan(d.y, d.x);
	vec2 flow_p = vec2(ang * 3.8, rad * 5.2);
	vec2 warp = vec2(noise2d(flow_p * 1.4 + vec2(3.1, 1.7)), noise2d(flow_p * 1.4 + vec2(-2.4, 6.3))) - 0.5;
	vec2 vp = d * 6.4 + warp * 1.45;
	float v1 = ridge_vein(vp);
	float v2 = ridge_vein(vp * 2.15 + warp * 0.9 + vec2(7.3, -4.1));
	float v3 = ridge_vein(vp * 4.30 - warp * 0.6 + vec2(-5.2, 8.7));
	float branch = clamp(v1 * 0.95 + v2 * 0.70 + v3 * 0.45, 0.0, 1.0);
	float thresh = mix(0.62, 0.22, clamp(edge_mask * amt * (0.85 + 0.25 * pulse_t), 0.0, 1.0));
	return smoothstep(thresh, thresh + 0.22, branch) * edge_mask;
}

float psx_bayer(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float speed_line_layer(vec2 d, float rn, float cells, float seed, float step_hz, float drive, float density, float px, float grow, float punch, float fx_scale) {
	float a_norm = (atan(d.y, d.x) + 3.14159265) / 6.2831853;
	float tick = floor(TIME * step_hz);
	float cell = floor(a_norm * cells);
	float id = cell * 1.0 + seed + tick * 31.7;
	float rnd = hash11(id * 3.1);
	float present = step(1.0 - density * clamp(drive, 0.0, 1.0) * mix(0.45, 1.0, grow) * (1.0 + punch * 1.6), rnd);
	float off = (hash11(id * 7.7 + 1.0) - 0.5) * 0.62;
	float perp = abs(fract(a_norm * cells) - 0.5 - off) * (6.2831853 / cells) * rn;
	float edge_push = (1.0 - fx_scale) * 0.38;
	float r0 = mix(0.62, 0.92, hash11(id * 5.3 + 2.0)) + (1.0 - grow) * 0.16 - punch * 0.20 + edge_push;
	float len = mix(0.20, 0.52, hash11(id * 2.9 + 4.0)) * (0.7 + 0.5 * clamp(drive, 0.0, 1.0)) * mix(0.55, 1.35, grow) * (1.0 + punch * 1.1) * mix(0.35, 1.0, fx_scale);
	float t_in = floor(smoothstep(r0, r0 + len, rn) * 4.0) / 4.0;
	float width = px * mix(0.35, 1.9, t_in) * mix(0.65, 2.0, grow) * (1.0 + punch * 0.9) * mix(0.8, 1.35, hash11(id * 1.7 + 9.0)) * mix(0.45, 1.0, fx_scale);
	float body = step(perp, width);
	float strength = body * t_in * present * mix(0.55, 1.0, hash11(id * 11.1));
	return strength * step(r0, rn);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);

	vec2 center = vec2(0.5, 0.5) + motion_bias * 0.035 + vec2(0.0, slide_factor * 0.045 - slam_factor * 0.05);
	vec2 delta = uv - center;
	vec2 delta_aspect = delta * aspect;
	float dist = length(delta_aspect);
	vec2 dir = dist > 0.0001 ? (delta / max(length(delta), 0.0001)) : vec2(0.0);

	float crit_hp = 0.0;
	float hb_double = 0.0;
	if (low_hp_factor > 0.001 || death_burst > 0.001) {
		crit_hp = smoothstep(0.42, 1.0, low_hp_factor);
		float beat_hz = mix(1.05, 2.35, low_hp_factor);
		float beat_ph = fract(TIME * beat_hz);
		float beat1 = exp(-pow((beat_ph - 0.14) * 14.0, 2.0));
		float beat2 = exp(-pow((beat_ph - 0.32) * 11.0, 2.0)) * 0.82;
		hb_double = clamp(beat1 + beat2, 0.0, 1.0);
	}

	float sfx = clamp(speed_fx_scale, 0.0, 1.0);
	float warp_amt = (smoothstep(0.28, 1.20, speed_norm) * 0.068 + accel_burst * 0.025 + slide_factor * smoothstep(0.30, 0.85, speed_norm) * 0.025 + slam_factor * 0.032) * sfx + low_hp_factor * (0.020 + 0.034 * hb_double) + death_burst * 0.085;
	vec2 warped_uv = center + delta * (1.0 - warp_amt * dist * dist);

	float speed_ca = (smoothstep(0.32, 1.22, speed_norm) * 0.0135 + accel_burst * 0.0055) * sfx;
	float low_hp_ca = low_hp_factor * (0.016 + 0.030 * crit_hp) * (0.60 + 0.78 * hb_double);
	float death_ca = death_burst * 0.048;
	float base_ca = speed_ca + aberration_spike * 0.014 + damage_flash * 0.013 + slide_factor * smoothstep(0.40, 0.90, speed_norm) * 0.0038 + slam_factor * 0.0065;
	float total_ca = 0.0;
	if (base_ca > 0.0001 || low_hp_ca > 0.0001 || death_ca > 0.0001) {
		float edge_weight = pow(clamp(dist * 1.38, 0.0, 1.35), 2.15);
		total_ca = base_ca * edge_weight + (low_hp_ca + death_ca) * (0.28 + 0.88 * edge_weight);
	}

	float glitch_x = 0.0;
	if (crit_hp > 0.001 || death_burst > 0.001) {
		float glitch_band = sin(TIME * 32.0 + floor(uv.y * 54.0) * 2.1);
		glitch_x = (crit_hp * hb_double * 0.0085 + death_burst * 0.022) * step(0.72, abs(glitch_band)) * sign(glitch_band);
	}

	vec3 col;
	if (total_ca < 0.0001 && abs(glitch_x) < 0.0001) {
		col = texture(screen_texture, clamp(warped_uv, vec2(0.001), vec2(0.999))).rgb;
	} else {
		vec2 ca_vec = normalize(dir + motion_bias * 0.35 + vec2(0.0001)) * total_ca + vec2(glitch_x, 0.0);
		vec2 uv_r = clamp(warped_uv + ca_vec * 1.15, vec2(0.001), vec2(0.999));
		vec2 uv_g = clamp(warped_uv + ca_vec * 0.15, vec2(0.001), vec2(0.999));
		vec2 uv_b = clamp(warped_uv - ca_vec * 1.05, vec2(0.001), vec2(0.999));
		col.r = texture(screen_texture, uv_r).r;
		col.g = texture(screen_texture, uv_g).g;
		col.b = texture(screen_texture, uv_b).b;
	}

	float blur_drive = (smoothstep(0.32, 1.18, speed_norm) * 0.0125 + accel_burst * 0.0072 + slide_factor * 0.0042 + slam_factor * 0.0065) * sfx;
	float blur_mask = smoothstep(mix(0.86, 0.44, sfx), 1.05, dist);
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

	float spd_gate = smoothstep(0.30, 1.05, speed_norm);
	float rush_drive = smoothstep(0.32, 1.08, speed_norm) + accel_burst * 0.54 * spd_gate + slam_factor * 0.32 + slide_factor * smoothstep(0.32, 0.85, speed_norm) * 0.24;
	rush_drive = clamp(rush_drive, 0.0, 1.45);
	if (sfx > 0.01 && rush_drive > 0.04) {
		vec2 psx_res = vec2(480.0, 270.0);
		vec2 cell_px = floor(uv * psx_res);
		vec2 chunk_uv = (cell_px + 0.5) / psx_res;
		vec2 sl_d = (chunk_uv - center) * 2.0;
		float rn = length(sl_d);
		float px = 2.0 / psx_res.y;
		float grow = smoothstep(0.55, 1.22, speed_norm);
		float punch = clamp(accel_burst * 1.18, 0.0, 1.0) * (0.06 + 0.94 * spd_gate * spd_gate);
		float l1 = speed_line_layer(sl_d, rn, 64.0, 3.0, 12.0, rush_drive, 0.30, px * 0.9, grow, punch, sfx);
		float l2 = speed_line_layer(sl_d, rn, 104.0, 41.0, 16.0, rush_drive, 0.24, px * 0.7, grow, punch, sfx);
		float lines = clamp(l1 + l2 * 0.8, 0.0, 1.0);
		float luma_sl = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 line_col = luma_sl > 0.62 ? vec3(0.22, 0.23, 0.24) : vec3(0.86, 0.87, 0.85);
		float amt = clamp(lines * (mix(0.30, 1.0, grow) + punch * 0.55) * (0.6 + 0.4 * clamp(rush_drive, 0.0, 1.0)) * mix(0.55, 1.0, sfx), 0.0, 1.0);
		if (amt > psx_bayer(cell_px)) {
			vec3 punch_col = luma_sl > 0.62 ? vec3(0.06, 0.07, 0.08) : vec3(1.0, 0.99, 0.95);
			col = mix(col, mix(line_col, punch_col, punch), clamp(mix(0.42, 0.94, grow) + punch * 0.5, 0.0, 1.0));
		}
		if (punch > 0.06) {
			float rim = smoothstep(mix(1.02, 0.80, sfx), 1.18, rn);
			float rim_band = step(0.5, fract((rn - TIME * 0.0) * 22.0 + hash11(floor(cell_px.x * 0.25) + floor(cell_px.y * 0.25) * 7.0)));
			float rim_amt = rim * punch * 0.55 * sfx;
			if (rim_amt * (0.55 + 0.45 * rim_band) > psx_bayer(cell_px + vec2(1.0, 2.0))) {
				col = mix(col, luma_sl > 0.62 ? vec3(0.10, 0.11, 0.12) : vec3(0.96, 0.96, 0.92), mix(0.22, 0.58, spd_gate));
			}
		}
	}
	float overdrive = smoothstep(0.65, 1.25, speed_norm);
	if (heavy_factor > 0.001 || (sfx > 0.01 && (overdrive > 0.001 || slam_factor > 0.001))) {
		float vig_radius = smoothstep(0.38, 1.08, dist);
		if (heavy_factor > 0.001) {
			float heavy_vig = heavy_factor * 0.32 * vig_radius;
			col = mix(col, col * heavy_tint, heavy_vig);
		}
		if (sfx > 0.01 && (overdrive > 0.001 || slam_factor > 0.001)) {
			col += flow_tint * (overdrive * 0.085 + slam_factor * 0.06) * sfx * pow(vig_radius, mix(3.6, 2.3, sfx));
		}
	}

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

	float vein_drive = clamp(max(low_hp_factor, max(damage_flash * 0.72, death_burst)), 0.0, 1.0);
	float dmg_edge = 0.0;
	if (vein_drive > 0.005 || low_hp_factor > 0.005 || damage_flash > 0.005 || death_burst > 0.005) {
		dmg_edge = pow(smoothstep(0.28, 1.04, dist), 1.65);
	}
	if (vein_drive > 0.01) {
		float veins = screen_edge_veins(uv, aspect, vein_drive, hb_double);
		if (veins > 0.01) {
			vec3 vein_dark = vec3(0.12, 0.008, 0.012);
			vec3 vein_core = vec3(0.68, 0.04, 0.05) * (0.78 + 0.52 * hb_double);
			vec3 vein_col = mix(vein_dark, vein_core, smoothstep(0.22, 0.85, veins));
			float vein_alpha = clamp(veins * (0.40 + 0.56 * vein_drive) * (0.76 + 0.34 * hb_double), 0.0, 0.92);
			col = mix(col, vein_col, vein_alpha);
		}
	}
	if (low_hp_factor > 0.005) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float red_keep = smoothstep(0.12, 0.38, col.r - max(col.g, col.b));
		col = mix(col, vec3(luma * 0.92), low_hp_factor * dmg_edge * 0.55 * (1.0 - red_keep * 0.75));
		float edge_pulse = low_hp_factor * (0.20 + 0.38 * hb_double + 0.22 * crit_hp * hb_double) * dmg_edge;
		vec3 pulse_col = mix(vec3(0.32, 0.02, 0.025), vec3(0.78, 0.04, 0.05), hb_double * (0.45 + 0.55 * crit_hp));
		col = mix(col, pulse_col, clamp(edge_pulse, 0.0, 0.68));
		if (crit_hp > 0.02) {
			vec2 psx_cell = floor(uv * vec2(480.0, 270.0));
			float outer_rim = smoothstep(0.66 - 0.14 * hb_double, 1.08, dist);
			float rim_dither = outer_rim * crit_hp * (0.35 + 0.65 * hb_double);
			if (rim_dither > psx_bayer(psx_cell)) {
				col = mix(col, vec3(0.56, 0.02, 0.03), 0.48 + 0.32 * hb_double);
			}
		}
	}
	if (damage_flash > 0.005) {
		float hit_vig = damage_flash * 0.58 * dmg_edge;
		col = mix(col, vec3(0.95, 0.08, 0.10), clamp(hit_vig, 0.0, 0.62));
		col += vec3(0.16, 0.01, 0.01) * damage_flash * (1.0 - dmg_edge) * 0.35;
	}
	if (death_burst > 0.005) {
		float db_vig = clamp(death_burst * (0.14 + 0.48 * dmg_edge), 0.0, 0.64);
		col = mix(col, vec3(0.42, 0.015, 0.02), db_vig);
		col += vec3(0.28, 0.05, 0.03) * pow(death_burst, 2.8) * (1.0 - dmg_edge * 0.65);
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
