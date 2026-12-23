shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

uniform int patch_kind = 0;
uniform float strength : hint_range(0.1, 1.0) = 0.92;
uniform float edge_roughness : hint_range(0.0, 1.0) = 0.65;
uniform int blob_count = 0;
uniform vec4 blobs[32];

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.22;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	return mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
}

float fbm3d(vec3 p) {
	float v = 0.0;
	float a = 0.54;
	vec3 q = p;
	for (int i = 0; i < 3; i++) {
		v += a * noise3d(q);
		q = q * 2.12 + vec3(11.3, -7.1, 17.9);
		a *= 0.48;
	}
	return v;
}

vec2 voronoi_edge_and_cell(vec3 p) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	ivec3 b = ivec3(floor(fp - 0.5));
	float d1 = 8.0;
	float d2 = 8.0;
	float cell_id = 0.5;
	for (int z = 0; z <= 1; z++) {
		for (int y = 0; y <= 1; y++) {
			for (int x = 0; x <= 1; x++) {
				vec3 g = vec3(b + ivec3(x, y, z));
				vec3 cid = ip + g;
				vec3 o = hash33(cid) * 0.80 + 0.10;
				vec3 r = g + o - fp;
				float d = dot(r, r);
				if (d < d1) {
					d2 = d1;
					d1 = d;
					cell_id = hash31(cid + vec3(7.1, -3.4, 11.8));
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), cell_id);
}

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
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wp = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	vec3 an = abs(wn);
	vec2 uv_tri;
	if (an.y > an.x && an.y > an.z) {
		uv_tri = wp.xz;
	} else if (an.x > an.z) {
		uv_tri = wp.zy;
	} else {
		uv_tri = wp.xy;
	}

	float er = clamp(edge_roughness, 0.0, 1.0);
	int cnt = min(blob_count, 32);
	float bound_mult = 1.08 + 1.25 * er;
	bool near_any = false;
	for (int i = 0; i < cnt; i++) {
		vec4 b = blobs[i];
		float r = max(b.w, 0.25) * bound_mult;
		vec2 d0 = v_local_pos.xz - b.xz;
		if (dot(d0, d0) <= r * r) {
			near_any = true;
			break;
		}
	}
	if (!near_any) {
		discard;
	}

	float cam_dist = length(wp - CAMERA_POSITION_WORLD);
	vec2 warp_lo = vec2(
		noise3d(wp * 0.34 + vec3(13.7, 2.1, -9.4)),
		noise3d(wp * 0.34 + vec3(-7.3, 11.8, 5.6))
	) - 0.5;
	vec2 warp_mid = vec2(
		noise3d(wp * 1.12 + vec3(-4.2, 8.9, 14.3)),
		noise3d(wp * 1.12 + vec3(9.6, -6.5, -11.2))
	) - 0.5;
	vec2 warp_hi = vec2(0.0);
	if (cam_dist < 32.0) {
		warp_hi = vec2(
			noise3d(wp * 3.10 + vec3(17.1, -3.8, 6.4)),
			noise3d(wp * 3.10 + vec3(-12.4, 5.2, -8.9))
		) - 0.5;
	}
	vec2 total_warp = (warp_lo * 0.92 + warp_mid * 0.44 + warp_hi * 0.16) * er;

	float field = 0.0;
	float outer_field = 0.0;
	for (int i = 0; i < cnt; i++) {
		vec4 b = blobs[i];
		float r = max(b.w, 0.25);
		vec2 d = (v_local_pos.xz - b.xz) + total_warp * (r * 0.78);
		float dist = length(d) / r;
		float contrib = clamp(1.0 - dist * dist, 0.0, 1.0);
		contrib = contrib * contrib;
		field += contrib;
		float dist_o = length(d) / (r * (1.08 + 0.30 * er));
		float co = clamp(1.0 - dist_o * dist_o, 0.0, 1.0);
		outer_field += co * co;
	}

	if (outer_field <= 0.012) {
		discard;
	}

	vec3 m_warp = vec3(
		noise3d(wp * 0.32 + vec3(19.2, 4.7, -8.3)),
		noise3d(wp * 0.32 + vec3(-6.4, 15.1, 11.8)),
		noise3d(wp * 0.32 + vec3(7.5, -13.6, 5.2))
	) - 0.5;
	float n_macro = fbm3d(wp * 0.44 + m_warp * (1.4 + 1.4 * er) + vec3(4.3, -2.1, 7.8));
	float n_fine = fbm3d(wp * 1.75 + m_warp * (0.6 + 0.6 * er) - vec3(8.2, 5.1, -3.4));
	float n_micro = cam_dist < 28.0 ? noise3d(wp * 5.20 + vec3(-3.7, 9.1, 12.4)) : 0.5;
	float n_speck = noise3d(wp * 3.40 + vec3(2.9, -6.1, 8.3)) * noise3d(wp * 7.80 - vec3(5.4, 1.7, -4.8));

	float base_field = field * (0.62 + 0.52 * strength);
	float shape_val = base_field
		+ (n_macro - 0.5) * (0.28 + 0.68 * er)
		+ (n_fine - 0.5) * (0.12 + 0.44 * er)
		+ (n_micro - 0.5) * (0.34 * er);

	vec2 pbr_uv = uv_tri * tex_scale;
	vec3 t_alb = texture(tex_albedo, pbr_uv).rgb;
	vec3 t_nor = texture(tex_normal, pbr_uv).rgb;
	float t_rgh = texture(tex_roughness, pbr_uv).r;
	float t_luma = dot(t_alb, vec3(0.299, 0.587, 0.114));

	float mask = 0.0;
	vec3 col = vec3(0.2);
	float rough = 0.94;
	float norm_depth = 0.9;

	if (patch_kind == 0) {
		float feather = mix(0.14, 0.06, er);
		float thresh = 0.34;
		mask = smoothstep(thresh, thresh + feather, shape_val);
		if (er > 0.05) {
			float tendril = smoothstep(0.56 - 0.14 * er, 0.70 - 0.10 * er, n_fine) * smoothstep(0.10, 0.42, outer_field);
			float specks = smoothstep(0.46 - 0.16 * er, 0.58 - 0.14 * er, n_speck) * smoothstep(0.08, 0.38, outer_field) * er;
			mask = max(mask, max(tendril * 0.92, specks));
		}
		vec3 moss_dark = vec3(0.08, 0.11, 0.07);
		vec3 moss_mid = vec3(0.14, 0.19, 0.11);
		vec3 moss_tip = vec3(0.20, 0.24, 0.14);
		vec3 proc_col = mix(moss_dark, moss_mid, smoothstep(0.25, 0.72, n_macro));
		proc_col = mix(proc_col, moss_tip, smoothstep(0.55, 0.88, n_fine) * 0.42);
		vec3 t_desat = mix(vec3(t_luma), t_alb, 0.62);
		col = mix(proc_col, t_desat * vec3(0.46, 0.58, 0.40), 0.44);
		float edge_stain = smoothstep(thresh, thresh + 0.14, shape_val) * (1.0 - smoothstep(thresh + 0.15, thresh + 0.30, shape_val));
		col *= mix(1.0, 0.72, edge_stain * 0.58);
		rough = clamp(t_rgh * 0.42 + 0.55, 0.84, 0.99);
		norm_depth = 0.95;
	} else if (patch_kind == 1) {
		vec3 c_warp = vec3(
			noise3d(wp * 0.52 + vec3(5.2, -9.1, 3.7)),
			noise3d(wp * 0.52 + vec3(-8.4, 4.3, 11.2)),
			noise3d(wp * 0.52 + vec3(12.1, 7.6, -6.5))
		) - 0.5;
		vec2 vm = voronoi_edge_and_cell(wp * 0.42 + c_warp * 0.88);
		vec2 vf = voronoi_edge_and_cell(wp * 0.96 + c_warp * 1.12);
		float v_main = vm.x;
		float v_cell = vm.y;
		float v_fine = vf.x;
		float v_fcell = vf.y;
		float crack_core = 1.0 - smoothstep(0.0, 0.052, v_main);
		float hairline = (1.0 - smoothstep(0.0, 0.028, v_fine)) * 0.74;
		float total_crack = clamp(crack_core + hairline, 0.0, 1.0);
		float crack_lip = smoothstep(0.035, 0.10, v_main) * (1.0 - smoothstep(0.10, 0.22, v_main));

		float cell_break = ((v_cell - 0.5) * 0.58 + (v_fcell - 0.5) * 0.30) * er;
		float rubble_shape = shape_val + cell_break + (crack_core * (0.28 + 0.26 * er)) - (0.14 * (1.0 - n_fine));
		float feather = mix(0.12, 0.04, er);
		mask = smoothstep(0.32, 0.32 + feather, rubble_shape);
		if (er > 0.05) {
			float out_cracks = total_crack * smoothstep(0.06, 0.36, outer_field) * er;
			float chips = smoothstep(0.48 - 0.16 * er, 0.58 - 0.14 * er, n_speck) * smoothstep(0.10, 0.42, outer_field) * er;
			mask = max(mask, max(out_cracks * 0.95, chips));
		}

		float inner_pit = smoothstep(0.55, 0.95, field);
		vec3 cold_tex = mix(vec3(t_luma), t_alb, 0.34);
		vec3 rubble_col = cold_tex * vec3(0.52, 0.53, 0.54) * (0.76 + n_fine * 0.32);
		rubble_col = mix(rubble_col, rubble_col * 0.72, inner_pit * 0.45);
		rubble_col = mix(rubble_col, rubble_col * 1.24 + vec3(0.035), crack_lip * 0.55);
		rubble_col = mix(rubble_col, vec3(0.045, 0.048, 0.052), total_crack * 0.92);
		float crack_moss = crack_core * smoothstep(0.30, 0.80, wn.y) * smoothstep(0.46, 0.78, n_macro);
		rubble_col = mix(rubble_col, vec3(0.12, 0.17, 0.10), crack_moss * 0.58);
		col = rubble_col;
		rough = clamp(mix(t_rgh * 0.60 + 0.38, 0.99, total_crack), 0.78, 0.99);
		norm_depth = 1.35;
	} else {
		float feather = mix(0.14, 0.06, er);
		mask = smoothstep(0.34, 0.34 + feather, shape_val);
		if (er > 0.05) {
			float specks = smoothstep(0.47 - 0.15 * er, 0.58 - 0.13 * er, n_speck) * smoothstep(0.10, 0.42, outer_field) * er;
			mask = max(mask, specks);
		}
		vec3 soil = vec3(0.09, 0.11, 0.07);
		vec3 turf = vec3(0.14, 0.18, 0.11);
		vec3 dry = vec3(0.20, 0.20, 0.13);
		vec3 gcol = mix(soil, turf, smoothstep(0.25, 0.72, n_macro));
		gcol = mix(gcol, dry, smoothstep(0.60, 0.88, n_fine) * 0.38);
		vec3 t_desat = mix(vec3(t_luma), t_alb, 0.52);
		col = mix(gcol, t_desat * vec3(0.42, 0.54, 0.36), 0.38);
		rough = 0.97;
		norm_depth = 0.80;
	}

	if (mask < 0.12) {
		discard;
	}
	if (mask < 0.88) {
		if (bayer4(FRAGCOORD.xy) > mask) {
			discard;
		}
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.02;
	NORMAL_MAP = t_nor;
	NORMAL_MAP_DEPTH = norm_depth;
}
