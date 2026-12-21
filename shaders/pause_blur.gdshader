shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float pause_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + pause_amount * 2.8);

	vec3 c = texture(screen_tex, uv).rgb * 0.24;
	c += texture(screen_tex, uv + vec2(px.x, 0.0)).rgb * 0.12;
	c += texture(screen_tex, uv - vec2(px.x, 0.0)).rgb * 0.12;
	c += texture(screen_tex, uv + vec2(0.0, px.y)).rgb * 0.12;
	c += texture(screen_tex, uv - vec2(0.0, px.y)).rgb * 0.12;
	c += texture(screen_tex, uv + vec2(px.x, px.y)).rgb * 0.07;
	c += texture(screen_tex, uv + vec2(-px.x, px.y)).rgb * 0.07;
	c += texture(screen_tex, uv + vec2(px.x, -px.y)).rgb * 0.07;
	c += texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb * 0.07;

	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 desat = mix(c, vec3(luma) * vec3(0.92, 0.95, 0.98), pause_amount * 0.72);

	vec2 centered = uv * 2.0 - 1.0;
	float vig = smoothstep(0.35, 1.38, length(centered));
	float scan = 1.0 - (mod(floor(FRAGCOORD.y * 0.5), 2.0) * 0.08 * pause_amount);

	vec3 tinted = desat * mix(1.0, 0.34, pause_amount) * scan;
	tinted = mix(tinted, vec3(0.03, 0.035, 0.04), vig * 0.58 * pause_amount);

	COLOR = vec4(tinted, clamp(pause_amount * 1.15, 0.0, 1.0));
}
