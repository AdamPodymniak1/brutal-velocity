shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 grid = vec2(960.0, 540.0);

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 cell = floor(SCREEN_UV * grid);
	vec2 shift = (cell + 0.5) / grid * VIEWPORT_SIZE - FRAGCOORD.xy;
	vec2 at = UV + dFdx(UV) * shift.x + dFdy(UV) * shift.y;
	float back = clamp(1.0 - at.y * 2.0, 0.0, 1.0);
	back = UV.y < 0.5 ? 1.0 - clamp(at.y * 2.0, 0.0, 1.0) : 0.0;
	float run = noise(vec2(at.x * 14.0, back * 5.0 - TIME * 16.0)) * 0.6 + noise(vec2(at.x * 30.0, back * 11.0 - TIME * 27.0)) * 0.4;
	float shock = 0.55 + 0.45 * pow(0.5 + 0.5 * cos(back * 32.0), 2.0);
	float face = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.8);
	float body = (1.0 - smoothstep(0.25 + 0.55 * run, 1.0, back)) * mix(0.5, 1.15, run) * shock * mix(0.35, 1.0, face);
	vec3 tint = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.58, 0.22), smoothstep(0.0, 0.35, back));
	tint = mix(tint, vec3(0.92, 0.26, 0.10), smoothstep(0.4, 1.0, back));
	ALBEDO = floor(tint * body * 1.3 * 12.0 + 0.5) / 12.0;
}
