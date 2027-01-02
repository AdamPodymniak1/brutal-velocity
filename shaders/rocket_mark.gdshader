shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float due = 0.0;
uniform vec3 tone : source_color = vec3(0.56, 0.10, 0.05);

const float BAYER[16] = float[16](0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34);

void fragment() {
	vec2 cell = floor(UV * 44.0);
	vec2 p = ((cell + 0.5) / 44.0 - 0.5) * 2.0;
	float r = length(p);
	float rim = step(abs(r - 0.90), 0.055);
	float ring = step(abs(r - mix(0.90, 0.10, due)), 0.05);
	float core = step(r, 0.90) * mix(0.10, 0.62, due * due);
	float cross_way = step(min(abs(p.x), abs(p.y)), 0.03) * step(r, 0.90);
	float amount = max(max(rim, ring), max(core, cross_way * 0.8)) * smoothstep(0.0, 0.10, due);
	ivec2 k = ivec2(cell) & 3;
	if (amount < BAYER[k.y * 4 + k.x]) {
		discard;
	}
	ALBEDO = tone * (0.8 + 0.7 * due);
}
