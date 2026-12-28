shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

uniform float amount : hint_range(0.0, 1.0) = 1.0;
instance uniform float seed = 0.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = floor(UV * 96.0) / 96.0 * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float spikes = cloud(vec2(turn * 3.2 + seed * 7.0, seed * 3.1)) * 0.55 + cloud(vec2(turn * 9.0 + seed, seed)) * 0.28;
	float body = (0.26 + spikes * 0.72) * amount - far;
	float drops = cloud(at * 9.0 + seed * 13.0) - 0.74 - far * 0.10 - (1.0 - amount);
	float wet = max(body, drops * 1.6);
	if (wet < 0.0 || far > 0.98) {
		discard;
	}
	float thick = smoothstep(0.0, 0.30, wet);
	ALBEDO = mix(vec3(0.105, 0.004, 0.004), vec3(0.042, 0.001, 0.002), thick) * (0.8 + 0.4 * cloud(at * 14.0 + seed));
	ROUGHNESS = mix(0.6, 0.26, thick);
	SPECULAR = 0.28;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
