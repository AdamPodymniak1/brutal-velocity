shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

uniform vec2 psx_resolution = vec2(960.0, 540.0);
uniform vec3 fog_color : source_color = vec3(0.58, 0.61, 0.64);
uniform vec3 sky_top_color : source_color = vec3(0.53, 0.57, 0.61);
uniform float fog_start = 42.0;
uniform float fog_end = 165.0;
uniform float fog_max_density : hint_range(0.0, 1.0) = 1.0;
uniform float fog_steps = 28.0;
uniform float color_levels = 42.0;
uniform float dither_strength : hint_range(0.0, 0.10) = 0.018;
uniform float scanline_strength : hint_range(0.0, 0.12) = 0.012;

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 pix_coord = floor(SCREEN_UV * psx_resolution);
	vec2 uv = (pix_coord + 0.5) / psx_resolution;
	vec2 sub = vec2(0.25) / psx_resolution;

	vec3 col = (
		texture(screen_texture, uv + vec2(-sub.x, -sub.y)).rgb +
		texture(screen_texture, uv + vec2(sub.x, -sub.y)).rgb +
		texture(screen_texture, uv + vec2(-sub.x, sub.y)).rgb +
		texture(screen_texture, uv + vec2(sub.x, sub.y)).rgb
	) * 0.25;
	float depth_raw = texture(depth_texture, uv).r;

	vec4 ray_view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, 0.5, 1.0);
	vec3 ray_dir_view = normalize(ray_view.xyz / max(abs(ray_view.w), 0.000001) * sign(ray_view.w));
	vec3 ray_dir_world = normalize((INV_VIEW_MATRIX * vec4(ray_dir_view, 0.0)).xyz);
	vec3 env_fog = mix(fog_color, sky_top_color, smoothstep(0.08, 0.78, max(ray_dir_world.y, 0.0)));

	bool is_sky = (depth_raw <= 0.00001);
	if (is_sky) {
		col = env_fog;
	} else {
		vec3 ndc = vec3(uv * 2.0 - 1.0, depth_raw);
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		if (abs(view_pos.w) > 0.000001) {
			view_pos.xyz /= view_pos.w;
		}
		float radial_dist = length(view_pos.xyz);
		float fog_t = clamp((radial_dist - fog_start) / max(fog_end - fog_start, 1.0), 0.0, 1.0);
		fog_t = fog_t * fog_t * (3.0 - 2.0 * fog_t);
		float fog_stepped = floor(fog_t * fog_steps + 0.5) / fog_steps;
		float fog_mix = mix(fog_t, fog_stepped, 0.28) * fog_max_density;
		if (radial_dist >= fog_end) {
			fog_mix = 1.0;
		}
		col = mix(col, env_fog, fog_mix);
	}

	col = (col - 0.5) * 1.03 + 0.5;
	col = clamp(col, vec3(0.0), vec3(1.0));

	float d = bayer4(pix_coord);
	vec3 dithered = col + vec3(d * dither_strength);
	vec3 quantized = floor(dithered * color_levels + 0.5) / color_levels;
	col = mix(col, quantized, 0.58);

	float scan = sin(pix_coord.y * 3.14159265) * 0.5 + 0.5;
	col *= 1.0 - scan * scanline_strength;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
