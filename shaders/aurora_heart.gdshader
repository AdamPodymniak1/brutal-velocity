shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 grid = vec2(960.0, 540.0);
uniform vec3 cold : source_color = vec3(0.50, 1.0, 0.78);
uniform vec3 warm : source_color = vec3(1.0, 0.42, 0.62);
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float power = 1.0;
uniform float turn = 0.0;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 seat = VIEW_MATRIX * vec4(at, 1.0);
	float c = cos(turn);
	float s = sin(turn);
	vec2 p = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * vec4(seat.xyz + vec3(p, 0.0), 1.0);
}

void fragment() {
	vec2 cell = floor(SCREEN_UV * grid);
	vec2 shift = (cell + 0.5) / grid * VIEWPORT_SIZE - FRAGCOORD.xy;
	vec2 at = (UV + dFdx(UV) * shift.x + dFdy(UV) * shift.y) * 2.0 - 1.0;
	float r = length(at);
	float a = atan(at.y, at.x);
	float core = smoothstep(0.24, 0.10, r);
	float halo = exp(-r * 4.6) * 0.75;
	float star = 0.0;
	for (int i = 0; i < 4; i++) {
		float side = abs(sin(a - float(i) * 0.7853982)) * r;
		float long = i % 2 == 0 ? 1.0 : 0.55;
		star += smoothstep(0.030, 0.0, side - 0.012 * (1.0 - r)) * smoothstep(long, 0.0, r);
	}
	float ring = smoothstep(0.05, 0.0, abs(r - 0.40 - 0.03 * sin(a * 6.0 + TIME * 3.0))) * 0.35;
	vec3 tint = mix(cold, warm, hurt);
	vec3 col = (tint * (halo + ring + star * 0.8) + mix(vec3(0.92, 1.0, 0.97), vec3(1.0, 0.86, 0.90), hurt) * core) * power * smoothstep(1.0, 0.85, r);
	ALBEDO = floor(col * 20.0 + 0.5) / 20.0;
}
