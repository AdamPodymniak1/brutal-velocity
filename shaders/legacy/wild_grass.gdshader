shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;

global uniform vec3 player_world_pos;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying float v_height;
varying float v_tint;
varying float v_dry;
varying float v_slide_fade;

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
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	vec3 to_inst = inst_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(to_inst);
	float lod_scale = 1.0 - smoothstep(58.0, 96.0, cam_dist);
	v_slide_fade = 1.0;

	if (lod_scale <= 0.01) {
		VERTEX = vec3(0.0);
	} else {
		VERTEX *= lod_scale;
		v_height = clamp(1.0 - UV.y, 0.0, 1.0);
		v_tint = INSTANCE_CUSTOM.r;
		v_dry = INSTANCE_CUSTOM.b;

		float eye_h = CAMERA_POSITION_WORLD.y - player_world_pos.y;
		float slide_low = 1.0 - smoothstep(0.92, 1.42, eye_h);
		vec2 cam_fwd_xz = -INV_VIEW_MATRIX[2].xz;
		float fwd_len = length(cam_fwd_xz);
		cam_fwd_xz = fwd_len > 0.001 ? (cam_fwd_xz / fwd_len) : vec2(0.0, -1.0);
		vec2 to_xz = to_inst.xz;
		float fwd_proj = dot(to_xz, cam_fwd_xz);
		vec2 side_vec = to_xz - cam_fwd_xz * max(fwd_proj, 0.0);
		float side_dist = length(side_vec);
		float same_floor = 1.0 - smoothstep(1.2, 3.0, abs(inst_pos.y - player_world_pos.y));

		float in_front = smoothstep(-0.5, 0.8, fwd_proj);
		float lane_flat = in_front * (1.0 - smoothstep(8.0, 18.0, fwd_proj)) * (1.0 - smoothstep(1.5, 3.2, side_dist)) * slide_low * same_floor;
		float close_mask = (1.0 - smoothstep(0.7, 2.2, cam_dist)) * same_floor;
		float clear_amt = clamp(lane_flat * 0.82 + close_mask * (0.35 + 0.45 * slide_low), 0.0, 1.0);

		float flatten = mix(1.0, 0.50, clear_amt);
		VERTEX.y *= flatten;

		vec2 side_push = side_dist > 0.001 ? (side_vec / side_dist) : vec2(cam_fwd_xz.y, -cam_fwd_xz.x);
		VERTEX.x += side_push.x * clear_amt * 0.30 * v_height;
		VERTEX.z += side_push.y * clear_amt * 0.30 * v_height;

		float lane_dither = in_front * (1.0 - smoothstep(6.5, 16.0, fwd_proj)) * (1.0 - smoothstep(1.2, 2.7, side_dist)) * slide_low * same_floor;
		float ultra_close = 1.0 - smoothstep(0.65, 1.85, cam_dist);
		v_slide_fade = 1.0 - clamp(lane_dither * 0.54 + ultra_close * 0.44, 0.0, 0.58);

		float phase = INSTANCE_CUSTOM.g * 6.28318;
		float gust = sin(TIME * 1.55 + inst_pos.x * 0.14 + inst_pos.z * 0.12 + phase) * 0.095;
		float flutter = sin(TIME * 3.9 + inst_pos.x * 0.62 - inst_pos.z * 0.52 + phase * 1.8) * 0.035;
		float bend = v_height * v_height * flatten;
		VERTEX.x += (gust + flutter) * bend;
		VERTEX.z += (gust * 0.55 - flutter * 0.75) * bend;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (v_slide_fade < 0.98) {
		if (bayer4(FRAGCOORD.xy) > v_slide_fade) {
			discard;
		}
	}
	vec4 tex = texture(grass_tex, UV);
	if (tex.a < 0.42) {
		discard;
	}
	vec3 root_ao = mix(vec3(0.42, 0.45, 0.40), vec3(1.0), smoothstep(0.0, 0.55, v_height));
	vec3 dry_tint = mix(vec3(0.84, 0.88, 0.80), vec3(0.96, 0.90, 0.74), v_dry * 0.70);
	vec3 shade_var = mix(vec3(0.78, 0.84, 0.76), vec3(1.04, 1.00, 0.90), v_tint);
	vec3 col = tex.rgb * root_ao * dry_tint * shade_var;
	ALBEDO = col;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	BACKLIGHT = col * 0.10;
}
