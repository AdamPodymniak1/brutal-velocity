shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform vec4 trail_color : source_color = vec4(0.92, 0.62, 0.26, 1.0);
uniform float progress = 0.0;
uniform float beam_len = 24.0;
uniform float pixel_density = 11.0;
uniform float seed_val = 0.0;

float bayer4(ivec2 p) {
	int idx = (p.y & 3) * 4 + (p.x & 3);
	int m[16] = int[16](
		0, 8, 2, 10,
		12, 4, 14, 6,
		3, 11, 1, 9,
		15, 7, 13, 5
	);
	return (float(m[idx]) + 0.5) / 16.0;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float u_cells = clamp(floor(beam_len * pixel_density), 18.0, 440.0);
	float v_cells = 5.0;
	vec2 cell = floor(vec2(UV.x * u_cells, UV.y * v_cells));
	float uq = (cell.x + 0.5) / u_cells;
	float vq = (cell.y + 0.5) / v_cells;
	float dist_center = abs(vq - 0.5) * 2.0;

	float fade = clamp(1.0 - progress, 0.0, 1.0);
	float step_fade = floor(fade * 5.0 + 0.999) / 5.0;

	float head_pos = clamp(progress * 3.8 + 0.18, 0.0, 1.35);
	float slug_len = clamp(9.0 / max(beam_len, 1.0), 0.14, 0.44);
	float in_slug = step(head_pos - slug_len, uq) * step(uq, head_pos);

	float n_cell = hash21(cell + vec2(seed_val * 17.0, floor(progress * 9.0) * 3.1));
	float drift_mask = step(0.16 + progress * 0.56, n_cell + (1.0 - dist_center) * 0.66);

	float muzzle_pinch = mix(0.42, 1.0, smoothstep(0.0, 0.035, uq));
	float core_w = mix(0.36, 0.60, in_slug) * (0.58 + 0.42 * step_fade) * muzzle_pinch;
	float edge_w = mix(0.78, 1.0, in_slug) * (0.50 + 0.50 * step_fade) * muzzle_pinch;

	float alpha_v = 0.0;
	if (dist_center <= core_w) {
		alpha_v = mix(0.84 * step_fade, 1.0, in_slug);
	} else if (dist_center <= edge_w && drift_mask > 0.5) {
		alpha_v = mix(0.66 * step_fade, 0.95, in_slug);
	}

	float dash_break = step(0.14, fract(cell.x * 0.34 + seed_val));
	alpha_v *= mix(dash_break, 1.0, in_slug * 0.90 + step_fade * 0.55);

	float dither = bayer4(ivec2(cell));
	if (alpha_v <= dither || step_fade <= 0.01) {
		discard;
	}

	vec3 col = trail_color.rgb;
	if (in_slug > 0.5 && dist_center <= 0.45 * muzzle_pinch) {
		col = core_color.rgb;
	} else if (dist_center <= 0.28 * muzzle_pinch && step_fade > 0.45) {
		col = mix(trail_color.rgb, core_color.rgb, 0.72);
	} else if (dist_center > 0.56 * muzzle_pinch) {
		col = trail_color.rgb * 0.22;
	}

	col = floor(col * 16.0 + 0.5) / 16.0;
	ALBEDO = col;
	ALPHA = 1.0;
}
