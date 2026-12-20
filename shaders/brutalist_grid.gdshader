shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;
global uniform vec3 player_velocity;
global uniform float player_speed_norm;
global uniform vec3 impact_world_pos;
global uniform float impact_progress;
global uniform float impact_strength;

uniform vec3 base_color : source_color = vec3(0.46, 0.47, 0.50);
uniform vec3 grid_color : source_color = vec3(0.24, 0.25, 0.28);
uniform vec3 major_grid_color : source_color = vec3(0.14, 0.15, 0.17);
uniform vec3 accent_color : source_color = vec3(0.17, 0.85, 1.0);
uniform float grid_scale = 1.0;
uniform float roughness_base : hint_range(0.1, 1.0) = 0.86;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.05;
uniform float emission_boost : hint_range(0.0, 4.0) = 1.0;

uniform int surface_mode = 0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

float grid_line(vec2 coord, float width) {
	vec2 g = abs(fract(coord - 0.5) - 0.5) / max(fwidth(coord), vec2(0.0005));
	float line = min(g.x, g.y);
	return 1.0 - smoothstep(0.0, width, line);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(normalize(v_world_normal));
	vec3 wp = v_world_pos;

	vec2 uv_tri;
	if (n.y > n.x && n.y > n.z) {
		uv_tri = wp.xz;
	} else if (n.x > n.z) {
		uv_tri = wp.zy;
	} else {
		uv_tri = wp.xy;
	}

	float minor_grid = grid_line(uv_tri * grid_scale, 1.35);
	float major_grid = grid_line(uv_tri * (grid_scale * 0.2), 2.1);

	float grain = concrete_noise(uv_tri * 3.5) * 0.6 + concrete_noise(uv_tri * 14.0) * 0.4;
	float panel_var = hash21(floor(uv_tri * (grid_scale * 0.2)));

	vec3 albedo = base_color * (0.90 + grain * 0.14 + (panel_var - 0.5) * 0.07);
	albedo = mix(albedo, grid_color, minor_grid * 0.48);
	albedo = mix(albedo, major_grid_color, major_grid * 0.78);

	vec2 panel_local = fract(uv_tri * (grid_scale * 0.2));
	float tie_dist = min(
		min(length(panel_local - vec2(0.12, 0.12)), length(panel_local - vec2(0.88, 0.12))),
		min(length(panel_local - vec2(0.12, 0.88)), length(panel_local - vec2(0.88, 0.88)))
	);
	float tie_hole = 1.0 - smoothstep(0.015, 0.028, tie_dist);
	albedo = mix(albedo, major_grid_color * 0.65, tie_hole * 0.65);

	vec3 emission = vec3(0.0);
	float rough = roughness_base + (grain - 0.5) * 0.12;
	float metal = metallic_base;

	if (surface_mode == 1) {
		float chev_x = uv_tri.x * 0.42;
		float chev_v = abs(fract(uv_tri.y * 0.25) - 0.5) * 1.35;
		float phase = fract(chev_x - chev_v);
		float aa = max(fwidth(chev_x - chev_v) * 1.5, 0.02);
		float band = smoothstep(0.35 - aa, 0.35 + aa, phase) * (1.0 - smoothstep(0.65 - aa, 0.65 + aa, phase));
		float vert_mask = smoothstep(0.06, 0.14, abs(fract(uv_tri.y * 0.25) - 0.5));
		float chevron = band * (0.45 + 0.55 * vert_mask);

		albedo = mix(albedo, accent_color * 0.92, chevron * 0.65);
		emission += accent_color * chevron * 0.42 * emission_boost;
		emission += accent_color * major_grid * 0.32;
		rough = 0.68;
	} else if (surface_mode == 2) {
		float pulse_wave = sin(TIME * 3.8 - length(fract(uv_tri * 0.25) - 0.5) * 10.0) * 0.5 + 0.5;
		float diag = sin((uv_tri.x + uv_tri.y) * 3.2 - TIME * 4.0) * 0.5 + 0.5;
		diag = smoothstep(0.55, 0.92, diag);
		albedo = mix(albedo, accent_color, 0.38 + diag * 0.28);
		emission += accent_color * (0.55 + pulse_wave * 0.45 + minor_grid * 0.65 + diag * 0.35) * emission_boost;
		rough = 0.32;
		metal = 0.35;
	} else if (surface_mode == 3) {
		float diag_coord = (uv_tri.x + uv_tri.y) * 0.72;
		float phase = fract(diag_coord);
		float aa = max(fwidth(diag_coord) * 1.5, 0.025);
		float hazard = smoothstep(0.25 - aa, 0.25 + aa, phase) * (1.0 - smoothstep(0.75 - aa, 0.75 + aa, phase));
		albedo = mix(albedo * 0.45, accent_color, hazard * 0.82);
		emission += accent_color * hazard * 0.30 * emission_boost;
		rough = 0.55;
	} else if (surface_mode == 4) {
		float scan = sin(wp.y * 2.4 - TIME * 4.5) * 0.5 + 0.5;
		emission += accent_color * (0.45 + scan * 0.55 + major_grid * 0.7) * emission_boost;
		rough = 0.38;
		metal = 0.2;
	}

	float dist_to_player = length(wp - player_world_pos);
	float wake_radius = mix(7.0, 22.0, clamp(player_speed_norm, 0.0, 1.3));
	float wake_prox = 1.0 - smoothstep(1.5, wake_radius, dist_to_player);
	float wake_energy = smoothstep(0.22, 1.05, player_speed_norm) * wake_prox;
	float grid_energy = max(minor_grid * 0.75, major_grid * 1.2);
	emission += accent_color * grid_energy * wake_energy * 1.45;

	if (impact_progress < 0.999 && impact_strength > 0.01) {
		float wave_r = impact_progress * 34.0;
		float d_imp = length(wp - impact_world_pos);
		float ring = smoothstep(2.6, 0.0, abs(d_imp - wave_r)) * (1.0 - impact_progress) * impact_strength;
		emission += accent_color * ring * (0.35 + grid_energy * 2.2);
	}

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	METALLIC = metal;
	EMISSION = emission;
}
