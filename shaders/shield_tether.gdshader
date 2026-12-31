shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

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

void fragment() {
	vec3 dark_col = vec3(0.16, 0.13, 0.10);
	vec3 brass_col = vec3(0.62, 0.43, 0.17);
	vec3 bone_col = vec3(0.82, 0.74, 0.54);

	float u_cells = clamp(floor(beam_len * 4.5), 14.0, 220.0);
	float v_cells = 7.0;
	vec2 cell = floor(vec2(UV.x * u_cells, UV.y * v_cells));
	float dc = abs((cell.y + 0.5) / v_cells - 0.5) * 2.0;
	float pulse = fract(UV.x * max(beam_len * 0.28, 2.0) - TIME * 2.8);
	float chev = smoothstep(0.16, 0.40, pulse) * (1.0 - smoothstep(0.60, 0.84, pulse));
	float a = 0.0;
	vec3 col = brass_col;
	if (dc < 0.38) {
		a = 0.98;
		col = mix(dark_col, bone_col, chev * 0.88 + flash_amt * 0.5);
	} else if (dc < 0.72) {
		a = 0.34 + chev * 0.42;
		col = mix(brass_col * 0.7, brass_col, chev);
	} else if (dc < 0.94) {
		a = 0.12;
		col = dark_col;
	}
	if (a <= bayer4(ivec2(cell))) {
		discard;
	}
	ALBEDO = floor(col * 16.0 + 0.5) / 16.0;
	ALPHA = 1.0;
}
