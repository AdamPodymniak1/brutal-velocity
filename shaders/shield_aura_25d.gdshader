shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float is_beam = 0.0;
uniform float beam_len = 18.0;
uniform float flash_amt = 0.0;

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

void vertex() {
	if (is_beam < 0.5) {
		vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(INV_VIEW_MATRIX[0].xyz * sx.x, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * sx.y, 0.0),
			vec4(INV_VIEW_MATRIX[2].xyz * sx.z, 0.0),
			MODEL_MATRIX[3]
		);
	}
}

void fragment() {
	vec3 cyan_col = vec3(0.27, 0.27, 0.22);
	vec3 gold_col = vec3(0.46, 0.30, 0.12);
	vec3 white_col = vec3(0.60, 0.54, 0.40);

	if (is_beam > 0.5) {
		float u_cells = clamp(floor(beam_len * 4.5), 14.0, 220.0);
		float v_cells = 7.0;
		vec2 cell = floor(vec2(UV.x * u_cells, UV.y * v_cells));
		float vq = (cell.y + 0.5) / v_cells;
		float dc = abs(vq - 0.5) * 2.0;
		float pulse = fract(UV.x * max(beam_len * 0.28, 2.0) - TIME * 2.8);
		float chev = smoothstep(0.16, 0.40, pulse) * (1.0 - smoothstep(0.60, 0.84, pulse));
		float alpha_v = 0.0;
		vec3 col = cyan_col;
		if (dc < 0.38) {
			alpha_v = 0.96;
			col = mix(vec3(0.16, 0.14, 0.12), white_col, chev * 0.85 + flash_amt * 0.5);
		} else if (dc < 0.72) {
			alpha_v = 0.30 + chev * 0.40;
			col = mix(cyan_col, gold_col, chev * 0.65);
		} else if (dc < 0.94) {
			alpha_v = 0.10;
			col = vec3(0.09, 0.08, 0.07);
		}
		if (alpha_v <= bayer4(ivec2(cell))) {
			discard;
		}
		ALBEDO = floor(col * 16.0 + 0.5) / 16.0;
		ALPHA = 1.0;
	} else {
		vec2 grid = vec2(32.0, 32.0);
		vec2 cell = floor(UV * grid);
		vec2 uq = (cell + 0.5) / grid - vec2(0.5);
		float r = length(uq) * 2.0;
		float ang = atan(uq.y, uq.x) + floor(TIME * 6.0) * 0.22;
		float hex_r = r * (0.92 + 0.08 * cos(ang * 6.0));
		if (hex_r > 0.98) {
			discard;
		}
		float ring_outer = step(0.76, hex_r) * step(hex_r, 0.96);
		float ring_inner = step(0.58, hex_r) * step(hex_r, 0.66);
		float scan = step(0.5, fract(cell.y * 0.33 - TIME * 3.0));
		float alpha_v = 0.04 + scan * 0.05 + flash_amt * 0.55;
		vec3 col = cyan_col;
		if (ring_outer > 0.5) {
			alpha_v = 0.80;
			col = mix(cyan_col, gold_col, 0.32 + 0.32 * sin(TIME * 7.0 + ang * 3.0));
		} else if (ring_inner > 0.5) {
			alpha_v = 0.30 + flash_amt * 0.38;
			col = cyan_col;
		}
		col = mix(col, white_col, clamp(flash_amt * 0.85, 0.0, 0.90));
		if (alpha_v <= bayer4(ivec2(cell))) {
			discard;
		}
		ALBEDO = floor(col * 16.0 + 0.5) / 16.0;
		ALPHA = 1.0;
	}
}
