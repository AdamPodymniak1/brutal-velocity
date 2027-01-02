shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;
global uniform vec3 player_velocity;
global uniform float player_speed_norm;
global uniform vec3 impact_world_pos;
global uniform float impact_progress;
global uniform float impact_strength;

uniform vec3 base_color : source_color = vec3(0.56, 0.56, 0.55);
uniform vec3 grid_color : source_color = vec3(0.36, 0.37, 0.38);
uniform vec3 major_grid_color : source_color = vec3(0.24, 0.25, 0.26);
uniform vec3 accent_color : source_color = vec3(0.80, 0.58, 0.30);
uniform float grid_scale = 1.0;
uniform float roughness_base : hint_range(0.1, 1.0) = 0.88;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.06;
uniform float emission_boost : hint_range(0.0, 4.0) = 1.0;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.16;
uniform float tex_strength : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.95;

uniform int surface_mode = 0;
uniform bool moves_with_object = false;
global uniform vec3 world_drift;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_paint_pos;
varying vec3 v_paint_normal;
varying float v_run;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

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

float fbm3d_organic(vec3 p, bool three_octaves) {
	mat3 rot = mat3(
		vec3(0.80, 0.48, -0.36),
		vec3(-0.36, 0.80, 0.48),
		vec3(0.48, -0.36, 0.80)
	);
	float v = 0.54 * noise3d(p);
	vec3 q = rot * p * 2.07 + vec3(11.3, -7.1, 17.9);
	v += 0.2592 * noise3d(q);
	if (three_octaves) {
		q = rot * q * 2.07 + vec3(11.3, -7.1, 17.9);
		v += 0.124416 * noise3d(q);
	} else {
		v += 0.062208;
	}
	return v;
}

float voronoi_crack_3d(vec3 p) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	ivec3 b = ivec3(floor(fp - 0.5));
	float d1 = 8.0;
	float d2 = 8.0;
	for (int z = 0; z <= 1; z++) {
		for (int y = 0; y <= 1; y++) {
			for (int x = 0; x <= 1; x++) {
				vec3 g = vec3(b + ivec3(x, y, z));
				vec3 o = hash33(ip + g) * 0.82 + 0.09;
				vec3 r = g + o - fp;
				float d = dot(r, r);
				if (d < d1) {
					d2 = d1;
					d1 = d;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

float concrete_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_paint_pos = moves_with_object ? VERTEX + vec3(7.3, 3.1, 5.7) : v_world_pos - world_drift;
	v_paint_normal = moves_with_object ? NORMAL : v_world_normal;
	v_run = moves_with_object ? VERTEX.z : dot(v_world_pos - world_drift, normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz));
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 n = abs(normalize(v_paint_normal));
	vec3 wp = v_paint_pos;
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);

	if (cam_dist > 170.0 && surface_mode == 0) {
		ALBEDO = base_color;
		ROUGHNESS = clamp(roughness_base, 0.38, 1.0);
		METALLIC = metallic_base;
		EMISSION = vec3(0.0);
	} else {

	vec2 uv_tri;
	if (n.y > n.x && n.y > n.z) {
		uv_tri = wp.xz;
	} else if (n.x > n.z) {
		uv_tri = wp.zy;
	} else {
		uv_tri = wp.xy;
	}

	float macro_var = noise3d(wp * 0.085);
	float hi_lod = 1.0 - smoothstep(14.0, 46.0, cam_dist);
	float lo_lod = 1.0 - smoothstep(32.0, 92.0, cam_dist);
	float fine_grain = 0.5;
	if (lo_lod > 0.001) {
		float grain_lo = concrete_noise(uv_tri * 2.4);
		if (hi_lod > 0.001) {
			float grain_hi = concrete_noise(uv_tri * 7.5);
			fine_grain = mix(0.5, mix(grain_lo, grain_lo * 0.65 + grain_hi * 0.35, hi_lod), lo_lod);
		} else {
			fine_grain = mix(0.5, grain_lo, lo_lod);
		}
	}
	float grime_streak = concrete_noise(vec2(uv_tri.x * 0.48, uv_tri.y * 0.06));
	float vert_weather = (1.0 - n.y) * (0.80 + grime_streak * 0.24) + n.y * (0.88 + macro_var * 0.16);

	vec3 albedo = base_color * (0.86 + fine_grain * 0.14 + (macro_var - 0.5) * 0.14) * vert_weather;
	float rough = roughness_base + (fine_grain - 0.5) * 0.10;
	vec3 norm_sample = vec3(0.5, 0.5, 1.0);

	if (tex_strength > 0.01) {
		vec2 pbr_uv = uv_tri * tex_scale;
		vec3 t_alb = texture(tex_albedo, pbr_uv).rgb;
		float t_luma = dot(t_alb, vec3(0.299, 0.587, 0.114));
		vec3 t_nat = mix(vec3(t_luma), t_alb, 0.88);
		albedo = mix(albedo, base_color * (0.48 + t_nat * 0.92) * vert_weather, tex_strength);
		float t_rough = texture(tex_roughness, pbr_uv).r;
		rough = mix(rough, clamp(t_rough * 0.78 + 0.22, 0.42, 0.98), tex_strength * 0.84);
		if (cam_dist < 65.0) {
			norm_sample = mix(norm_sample, texture(tex_normal, pbr_uv).rgb, tex_strength);
		}
	}

	if (cam_dist < 145.0) {
		float damp_n = noise3d(wp * 0.14 + vec3(3.1, 7.4, -2.2));
		if (cam_dist < 55.0) {
			damp_n = damp_n * 0.65 + noise3d(wp * 0.34 - vec3(5.8, -1.9, 6.7)) * 0.35;
		}
		float damp_stain = smoothstep(0.55, 0.84, damp_n);
		albedo *= mix(1.0, 0.76, damp_stain * 0.48);
	}

	if ((surface_mode == 0 || surface_mode == 1 || surface_mode == 5) && metallic_base < 0.16 && cam_dist < 82.0) {
		float crack_lod = smoothstep(82.0, 50.0, cam_dist);
		float stress_zone = smoothstep(0.44, 0.74, fbm3d_organic(wp * 0.055 + vec3(31.2, -14.8, 9.4), cam_dist < 42.0)) * crack_lod;
		if (stress_zone > 0.02) {
			vec3 c_warp = vec3(
				noise3d(wp * 0.42 + vec3(5.2, -9.1, 3.7)),
				noise3d(wp * 0.42 + vec3(-8.4, 4.3, 11.2)),
				noise3d(wp * 0.42 + vec3(12.1, 7.6, -6.5))
			) - 0.5;
			float edge_main = voronoi_crack_3d(wp * 0.20 + c_warp * 0.95);
			float main_width = mix(0.016, 0.048, stress_zone);
			float crack_core = (1.0 - smoothstep(0.0, main_width, edge_main)) * stress_zone;
			float crack_lip = (smoothstep(main_width * 0.65, main_width * 2.1, edge_main) * (1.0 - smoothstep(main_width * 2.1, main_width * 4.2, edge_main))) * stress_zone;
			float hairline = 0.0;
			if (cam_dist < 28.0 && stress_zone > 0.45) {
				float edge_fine = voronoi_crack_3d(wp * 0.54 + c_warp * 1.15);
				hairline = (1.0 - smoothstep(0.0, 0.022, edge_fine)) * smoothstep(28.0, 14.0, cam_dist) * smoothstep(0.45, 0.85, stress_zone) * 0.72;
			}

			float total_crack = clamp(crack_core + hairline * 0.78, 0.0, 1.0);
			albedo = mix(albedo, albedo * 1.16 + vec3(0.04), crack_lip * 0.42);
			albedo = mix(albedo, vec3(0.055, 0.058, 0.060), total_crack * 0.86);
			rough = mix(rough, 0.99, total_crack * 0.85);

			float crack_moss = crack_core * smoothstep(0.25, 0.85, wn.y) * smoothstep(0.35, 0.75, fine_grain);
			albedo = mix(albedo, vec3(0.14, 0.19, 0.12), crack_moss * 0.52);
		}
	}

	if (surface_mode == 0 && metallic_base < 0.16 && cam_dist < 130.0) {
		float moss_lod = smoothstep(130.0, 90.0, cam_dist);
		vec3 m_warp = vec3(
			noise3d(wp * 0.14 + vec3(19.2, 4.7, -8.3)),
			noise3d(wp * 0.14 + vec3(-6.4, 15.1, 11.8)),
			noise3d(wp * 0.14 + vec3(7.5, -13.6, 5.2))
		) - 0.5;
		float moss_macro = cam_dist < 75.0 ? fbm3d_organic(wp * 0.16 + m_warp * 2.6, cam_dist < 40.0) : (noise3d(wp * 0.16 + m_warp * 2.6) * 0.54 + 0.22);
		float up_pref = smoothstep(-0.15, 0.85, wn.y);
		float moss_thresh = mix(0.66, 0.53, up_pref);
		if (moss_macro * 0.74 + 0.26 > moss_thresh) {
			float moss_detail = cam_dist < 65.0 ? noise3d(wp * 0.68 + m_warp * 1.4) : 0.5;
			float moss_raw = moss_macro * 0.74 + moss_detail * 0.26;
			float moss_mask = smoothstep(moss_thresh, moss_thresh + 0.17, moss_raw) * moss_lod;
			if (moss_mask > 0.005) {
				moss_mask *= smoothstep(0.18, 0.55, moss_detail + 0.22);
				moss_mask *= (0.42 + 0.58 * up_pref);
				vec3 moss_dark = vec3(0.13, 0.17, 0.12);
				vec3 moss_mid = vec3(0.19, 0.24, 0.16);
				vec3 moss_tip = vec3(0.25, 0.28, 0.19);
				vec3 moss_col = mix(moss_dark, moss_mid, smoothstep(0.25, 0.75, moss_detail));
				moss_col = mix(moss_col, moss_tip, smoothstep(0.55, 0.90, fine_grain) * 0.42);
				albedo = mix(albedo, moss_col, clamp(moss_mask * 0.68, 0.0, 0.74));
				rough = mix(rough, 0.97, clamp(moss_mask * 0.65, 0.0, 0.70));
			}
		}
	}

	vec3 emission = vec3(0.0);
	float metal = metallic_base;

	if (surface_mode == 1) {
		float chev_x = v_run * 0.38;
		float chev_v = abs(fract(uv_tri.y * 0.22) - 0.5) * 1.35;
		float phase = fract(chev_x - chev_v);
		float aa = max(fwidth(chev_x - chev_v) * 1.5, 0.02);
		float band = smoothstep(0.36 - aa, 0.36 + aa, phase) * (1.0 - smoothstep(0.64 - aa, 0.64 + aa, phase));
		float vert_mask = 1.0 - smoothstep(0.36, 0.40, abs(fract(uv_tri.y * 0.22) - 0.5));
		float wear = 0.55 + 0.45 * concrete_noise(uv_tri * 1.8);
		float chevron = band * vert_mask * wear;
		albedo = mix(albedo, accent_color, chevron * 0.64);
		emission += accent_color * chevron * 0.09 * emission_boost;
		rough = 0.84;
	} else if (surface_mode == 2) {
		float pulse_wave = sin(TIME * 3.4 - length(fract(uv_tri * 0.25) - 0.5) * 10.0) * 0.5 + 0.5;
		float diag = sin((uv_tri.x + uv_tri.y) * 3.2 - TIME * 3.6) * 0.5 + 0.5;
		diag = smoothstep(0.55, 0.92, diag);
		albedo = mix(albedo, accent_color, 0.38 + diag * 0.24);
		emission += accent_color * (0.24 + pulse_wave * 0.22 + diag * 0.20) * emission_boost;
		rough = 0.54;
		metal = 0.28;
	} else if (surface_mode == 3) {
		float diag_coord = (uv_tri.x + uv_tri.y) * 0.68;
		float phase = fract(diag_coord);
		float aa = max(fwidth(diag_coord) * 1.5, 0.025);
		float hazard = smoothstep(0.25 - aa, 0.25 + aa, phase) * (1.0 - smoothstep(0.75 - aa, 0.75 + aa, phase));
		float wear = 0.62 + 0.38 * concrete_noise(uv_tri * 2.2);
		albedo = mix(albedo * 0.55, accent_color, hazard * 0.82 * wear);
		emission += accent_color * hazard * 0.08 * emission_boost;
		rough = 0.80;
	} else if (surface_mode == 4) {
		float scan = sin(wp.y * 2.2 - TIME * 3.8) * 0.5 + 0.5;
		albedo = mix(albedo, accent_color, 0.28);
		emission += accent_color * (0.16 + scan * 0.20) * emission_boost;
		rough = 0.58;
		metal = 0.28;
	} else if (surface_mode == 5) {
		float patch_n = noise3d(wp * 0.24) * 0.65 + noise3d(wp * 0.62) * 0.35;
		float tuft_mask = smoothstep(0.36, 0.72, patch_n);
		vec3 turf_col = mix(vec3(0.16, 0.21, 0.14), vec3(0.24, 0.27, 0.18), fine_grain);
		albedo = mix(albedo, turf_col, tuft_mask * 0.62);
		rough = clamp(rough, 0.88, 0.98);
	}

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.38, 1.0);
	METALLIC = metal;
	EMISSION = emission;
	if (tex_strength > 0.01 && cam_dist < 65.0) {
		NORMAL_MAP = norm_sample;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	}
}
