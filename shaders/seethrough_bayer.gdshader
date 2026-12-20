shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform int roughness_channel = 1;
uniform int metallic_channel = 2;
uniform float use_normal_map = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

uniform float fade_range = 12.5;
uniform float fade_radius = 2.4;
uniform float close_radius = 2.8;
uniform float max_fade : hint_range(0.0, 0.95) = 0.58;

varying vec3 v_world_pos;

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

float pick_chan(vec4 v, int ch) {
	if (ch == 0 || ch == 4) {
		return v.r;
	} else if (ch == 1) {
		return v.g;
	} else if (ch == 2) {
		return v.b;
	}
	return v.a;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_pix = v_world_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(to_pix);
	float eye_h = CAMERA_POSITION_WORLD.y - player_world_pos.y;
	float slide_low = 1.0 - smoothstep(0.92, 1.42, eye_h);
	float eff_range = fade_range + slide_low * 3.5;

	vec3 cam_fwd = normalize(-INV_VIEW_MATRIX[2].xyz);
	float fwd_proj = dot(to_pix, cam_fwd);
	vec3 perp_vec = to_pix - cam_fwd * max(fwd_proj, 0.0);
	float perp_dist = length(perp_vec);

	float in_front = smoothstep(-0.2, 0.8, fwd_proj);
	float cone_fade = in_front * (1.0 - smoothstep(eff_range * 0.35, eff_range, fwd_proj)) * (1.0 - smoothstep(fade_radius * 0.35, fade_radius, perp_dist));
	float close_fade = 1.0 - smoothstep(close_radius * 0.30, close_radius, cam_dist);
	float fade_amt = clamp(max(cone_fade, close_fade) * max_fade, 0.0, max_fade);
	if (fade_amt > 0.02) {
		if (bayer4(FRAGCOORD.xy) > (1.0 - fade_amt)) {
			discard;
		}
	}

	vec4 alb = texture(albedo_tex, UV) * albedo_color;
	float r_tex = pick_chan(texture(roughness_tex, UV), roughness_channel);
	float m_tex = pick_chan(texture(metallic_tex, UV), metallic_channel);

	ALBEDO = alb.rgb;
	ROUGHNESS = clamp(roughness_val * r_tex, 0.04, 1.0);
	METALLIC = clamp(metallic_val * m_tex, 0.0, 1.0);
	if (use_normal_map > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
