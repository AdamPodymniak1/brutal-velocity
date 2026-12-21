shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float progress = 0.0;
uniform float is_sigil = 0.0;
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
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	float t = clamp(progress, 0.0, 1.0);
	float open_e = smoothstep(0.0, 0.36, t);
	float close_e = 1.0 - smoothstep(0.48, 1.0, t);
	float env = open_e * close_e;
	if (env <= 0.01) {
		discard;
	}

	float step_t = floor(t * 14.0);
	vec3 col = vec3(0.05, 0.04, 0.06);
	float alpha_v = 0.0;

	if (is_sigil > 0.5) {
		vec2 grid = vec2(28.0, 28.0);
		vec2 cell = floor(UV * grid);
		vec2 uq = (cell + 0.5) / grid - vec2(0.5);
		float ang = 0.785398 + step_t * 0.14;
		float c = cos(ang);
		float s = sin(ang);
		vec2 ruv = vec2(uq.x * c - uq.y * s, uq.x * s + uq.y * c);
		float box_d = max(abs(ruv.x), abs(ruv.y)) * 2.0;
		float rad = mix(0.18, 0.96, open_e);
		float ring_outer = abs(box_d - rad);
		float ring_inner = abs(box_d - rad * 0.64);
		float jitter = hash21(cell + vec2(step_t, seed_val));

		if (ring_outer < 0.095) {
			col = (jitter > 0.45) ? vec3(0.95, 0.92, 0.84) : vec3(0.86, 0.24, 0.18);
			alpha_v = env * 1.15;
		} else if (ring_inner < 0.065) {
			col = vec3(0.84, 0.22, 0.18);
			alpha_v = env * 0.95;
		} else if (box_d < rad * 0.62) {
			col = vec3(0.04, 0.03, 0.05);
			alpha_v = env * 0.72;
		}
		float d = bayer4(ivec2(cell));
		if (alpha_v <= d) {
			discard;
		}
	} else {
		vec2 grid = vec2(24.0, 44.0);
		vec2 cell = floor(UV * grid);
		vec2 uq = (cell + 0.5) / grid;
		float dx = abs(uq.x - 0.5) * 2.0;
		float dy = abs(uq.y - 0.5) * 2.0;

		float row_n = hash21(vec2(cell.y, step_t * 3.1 + seed_val));
		float cell_n = hash21(cell + vec2(step_t * 5.7, seed_val));

		float tear_h = mix(0.14, 1.0, smoothstep(0.0, 0.30, t));
		float taper = clamp(1.0 - pow(dy / max(tear_h, 0.05), 1.6), 0.0, 1.0);
		float peak_w = mix(0.16, 0.82, open_e) * mix(0.32, 1.0, close_e);
		float half_w = peak_w * taper * (0.76 + row_n * 0.42);

		if (dy > tear_h) {
			discard;
		}

		float scan = step(0.5, fract(cell.y * 0.5 + step_t * 0.5));
		if (dx <= half_w) {
			float rim = half_w - dx;
			if (rim < 0.11) {
				col = (scan > 0.5 || cell_n > 0.58) ? vec3(0.96, 0.93, 0.86) : vec3(0.88, 0.22, 0.16);
				alpha_v = env * 1.25;
			} else if (rim < 0.22) {
				col = vec3(0.76, 0.18, 0.15);
				alpha_v = env * 1.05;
			} else {
				col = (cell_n > 0.86) ? vec3(0.92, 0.88, 0.80) : vec3(0.04, 0.03, 0.05);
				alpha_v = env * 0.92;
			}
		} else if (dx <= half_w + 0.18 && cell_n > 0.66) {
			col = (cell_n > 0.82) ? vec3(0.95, 0.92, 0.84) : vec3(0.84, 0.22, 0.16);
			alpha_v = env * 0.78;
		} else {
			discard;
		}

		float d = bayer4(ivec2(cell));
		if (alpha_v <= d) {
			discard;
		}
	}

	col = floor(col * 16.0 + 0.5) / 16.0;
	ALBEDO = col;
	ALPHA = 1.0;
}
