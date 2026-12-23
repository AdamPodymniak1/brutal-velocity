shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float intensity : hint_range(0.0, 2.5) = 0.0;
uniform float growth : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 1.0;
uniform vec3 sprite_color : source_color = vec3(0.95, 0.10, 0.08);
uniform vec3 core_color : source_color = vec3(1.0, 0.72, 0.64);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Sharp piecewise-linear jagged displacement (looks like real electric lightning, not smooth sine!)
float jag1d(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash11(i), hash11(i + 1.0), f) - 0.5;
}

float bolt_path(float y, float s) {
	float j = jag1d(y * 5.0 + s * 13.1) * 0.22
		+ jag1d(y * 13.0 + s * 29.7) * 0.085
		+ jag1d(y * 31.0 + s * 53.3) * 0.032
		+ jag1d(y * 70.0 + s * 89.1) * 0.012;
	return j;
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
	// Y-axis billboard facing camera so lightning strikes vertically down the sky
	vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_up = vec3(0.0, 1.0, 0.0);
	vec3 world_pos = MODEL_MATRIX[3].xyz
		+ cam_right * VERTEX.x * length(MODEL_MATRIX[0].xyz)
		+ cam_up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}
	vec2 uv = UV;
	float x = uv.x - 0.5;
	float y = 1.0 - uv.y; // 1.0 = storm cloud top, 0.0 = bottom strike tip

	// Leader travels steadily downward from y=1.0 -> y=0.0 as growth goes 0.0 -> 1.0
	float g = clamp(growth, 0.0, 1.0);
	float leader_y = 1.0 - g * 0.98;
	if (y < leader_y - 0.04) {
		discard;
	}
	float main_grow_mask = smoothstep(leader_y - 0.02, leader_y + 0.05, y);

	// 1. Main jagged lightning bolt trunk
	float main_x = bolt_path(y, seed) * 0.85 + (hash11(seed * 3.7) - 0.5) * 0.14;
	float d_main = abs(x - main_x);
	float trunk_w = mix(0.0032, 0.0068, y);
	float core_main = exp(-d_main / trunk_w) * main_grow_mask;
	float glow_main = exp(-d_main / (trunk_w * 7.5)) * 0.55 * main_grow_mask;
	// Bright advancing ionized leader tip while growing
	float tip_flash = exp(-pow((y - leader_y) * 28.0, 2.0)) * exp(-d_main * 36.0) * (1.0 - smoothstep(0.90, 1.0, g)) * 1.4;

	// 2. Five realistic forked jagged branches splitting diagonally downward off the main bolt
	float branches = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float bid = seed * 17.3 + fi * 11.9;
		float by_start = mix(0.32, 0.88, hash11(bid + 1.1));
		float by_len = mix(0.16, 0.36, hash11(bid + 2.7));
		float by_end = max(0.04, by_start - by_len);
		// Branch only grows AFTER the main leader reaches by_start!
		float b_prog = clamp((by_start - leader_y) / max(by_len * 0.95, 0.05), 0.0, 1.0);
		if (b_prog > 0.01 && y <= by_start && y >= by_end) {
			float b_cur_tip = mix(by_start, by_end, b_prog);
			if (y >= b_cur_tip - 0.02) {
				float bt = (by_start - y) / max(by_len, 0.05);
				float dir_s = hash11(bid + 4.3) < 0.5 ? -1.0 : 1.0;
				float slope = dir_s * mix(0.38, 0.85, hash11(bid + 5.9));
				float start_x = bolt_path(by_start, seed) * 0.85 + (hash11(seed * 3.7) - 0.5) * 0.14;
				float bx = start_x + slope * (by_start - y) + bolt_path(y * 1.8, bid) * 0.32 * bt;
				float db = abs(x - bx);
				float bw = mix(0.0028, 0.0010, bt);
				float b_tip_mask = smoothstep(b_cur_tip - 0.015, b_cur_tip + 0.03, y);
				float b_taper = (1.0 - bt * 0.65) * b_tip_mask;
				branches += (exp(-db / bw) * 0.85 + exp(-db / (bw * 6.5)) * 0.32) * b_taper;
			}
		}
	}

	// 3. Soft red cloud-sheet illumination around the upper strike + atmospheric bloom around bolt
	vec2 cloud_d = vec2((x - main_x) * 1.45, (y - 0.72) * 2.5);
	float cloud_glow = exp(-dot(cloud_d, cloud_d) * 3.8) * 0.42 * smoothstep(0.0, 0.25, g);
	float sheet_glow = exp(-d_main * 5.6) * 0.20 * main_grow_mask;

	float hot = (core_main * 1.35 + tip_flash + branches * 0.95) * intensity;
	float halo = (glow_main + cloud_glow + sheet_glow) * intensity;
	float total = hot + halo;

	// Wide soft vignette on all 4 quad edges (valid edge0 < edge1 for GLSL/Vulkan)
	float edge_fade = smoothstep(0.0, 0.22, uv.x) * (1.0 - smoothstep(0.78, 1.0, uv.x)) * smoothstep(0.0, 0.14, y) * (1.0 - smoothstep(0.70, 1.0, y));
	total *= edge_fade;
	if (total < 0.02) {
		discard;
	}
	if (total < 0.16 && bayer4(FRAGCOORD.xy) > total * 6.2) {
		discard;
	}

	vec3 col = mix(sprite_color, core_color, clamp(hot * 0.72, 0.0, 1.0));
	ALBEDO = col * clamp(total, 0.0, 2.8);
	ALPHA = clamp(total, 0.0, 1.0);
}
