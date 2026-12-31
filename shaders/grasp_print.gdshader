shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never;

uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
}

void fragment() {
	float frame = seed > 0.5 ? 6.0 : 7.0;
	vec4 col = textureLod(sheet, (vec2(frame, 0.0) + clamp(UV, vec2(0.01), vec2(0.99))) / vec2(8.0, 2.0), 0.0);
	float worn = fract(sin(dot(floor(UV * 44.0), vec2(12.9898, 78.233)) + seed * 40.0) * 43758.5453);
	if (col.a < 0.5 || UV.y > 0.70 || worn > 0.80) {
		discard;
	}
	ALBEDO = vec3(0.052, 0.022, 0.018) * (0.6 + 0.6 * col.r);
	ROUGHNESS = 0.7;
}
