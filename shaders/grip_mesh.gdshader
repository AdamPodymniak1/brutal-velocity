shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

uniform vec3 zinc : source_color = vec3(0.62, 0.66, 0.66);
uniform vec3 rust : source_color = vec3(0.42, 0.23, 0.12);
uniform vec3 hollow : source_color = vec3(0.020, 0.030, 0.032);
uniform sampler2D grime : source_color, filter_nearest_mipmap, repeat_enable;
uniform float cell = 0.30;
uniform float strand_wide = 0.125;
uniform vec2 under = vec2(0.035, -0.045);

const float TALL = 0.62;
const float LINES = 540.0;

vec2 web(vec2 at) {
	vec2 q = at / vec2(cell, cell * TALL);
	return abs(fract(vec2(q.x + q.y, q.x - q.y)) - 0.5);
}

float fill(vec2 d, vec2 blur) {
	vec2 hit = clamp((vec2(strand_wide) - d) / max(blur, vec2(0.02)) + 0.5, vec2(0.0), vec2(1.0));
	return max(hit.x, hit.y);
}

void fragment() {
	float grit = max(1.0, VIEWPORT_SIZE.y / LINES);
	vec2 along = dFdx(UV) * grit;
	vec2 down = dFdy(UV) * grit;
	vec2 size = vec2(cell, cell * TALL);
	vec2 a = along / size;
	vec2 b = down / size;
	vec2 blur = vec2(length(vec2(a.x + a.y, b.x + b.y)), length(vec2(a.x - a.y, b.x - b.y)));
	float foot = max(length(along), length(down));
	vec2 at = mix(floor(UV * 64.0 + 0.5) / 64.0, UV, step(0.010, foot));
	float calm = smoothstep(0.16, 0.46, max(blur.x, blur.y));
	vec2 near = web(at);
	float strand = fill(near, blur);
	float below = fill(web(at + under), blur);
	float dirt = texture(grime, UV * 0.23).r;
	float worn = smoothstep(0.44, 0.66, dirt);
	vec3 metal = mix(zinc, rust, worn * 0.75) * (0.72 + 0.5 * texture(grime, UV * 0.9).r);
	vec3 deep = mix(hollow, metal * 0.22, below);
	vec3 flat_tone = mix(mix(hollow, metal * 0.22, 0.44), metal, 0.38);
	ALBEDO = mix(mix(deep, metal, strand), flat_tone, calm);
	vec2 lean = near.x < near.y ? vec2(1.0, 1.0) : vec2(1.0, -1.0);
	NORMAL = normalize(NORMAL + (TANGENT * lean.x + BINORMAL * lean.y) * 0.22 * strand * (1.0 - smoothstep(0.05, 0.22, max(blur.x, blur.y))));
	METALLIC = 0.0;
	ROUGHNESS = mix(0.95, mix(0.52, 0.80, calm), strand * (1.0 - worn));
	SPECULAR = 0.45 * strand * (1.0 - 0.6 * calm);
}
