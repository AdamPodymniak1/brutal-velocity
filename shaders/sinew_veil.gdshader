shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 deep : source_color = vec3(0.10, 0.008, 0.010);
uniform vec3 wet : source_color = vec3(0.42, 0.030, 0.026);
uniform float low = 4.0;
uniform float lid = 11.4;
uniform float peak = 16.3;
uniform float bow = 0.0;
uniform float open = 1.0;
uniform float reach = 25.4;

varying vec2 v_at;

void vertex() {
	float r = mix(1.0, reach, UV.x) * mix(0.35, 1.0, smoothstep(0.2, 1.0, open));
	float top = mix(lid, peak, smoothstep(9.8, 11.0, r));
	float foot = mix(top, low, smoothstep(0.0, 1.0, open));
	float f = clamp((r - 1.0) / 19.2, 0.0, 1.3);
	float y = mix(foot, top, UV.y);
	float a = -bow * f * f;
	float x = 0.22 * sin(TIME * 2.6 + r * 0.8 + y * 0.7) * (0.3 + UV.y);
	VERTEX = vec3(x * cos(a) + r * sin(a), y, r * cos(a) - x * sin(a));
	NORMAL = normalize(vec3(cos(a), 0.0, -sin(a)));
	v_at = vec2(r, y);
}

float strand(vec2 p, vec2 way, float gap, float thin) {
	float d = dot(p, way) + 0.35 * sin(dot(p, vec2(-way.y, way.x)) * 0.9 + gap * 7.0);
	return step(1.0 - thin, abs(fract(d / gap) * 2.0 - 1.0));
}

void fragment() {
	vec2 at = floor(v_at * 11.0) / 11.0;
	vec4 skin = texture(skin_tex, at * vec2(0.055, 0.075) + vec2(0.0, TIME * 0.012));
	float web = strand(at, vec2(1.0, 0.0), 0.62, 0.20);
	web = max(web, strand(at, vec2(0.78, 0.62), 1.30, 0.13));
	web = max(web, strand(at, vec2(0.74, -0.67), 1.55, 0.12));
	web = max(web, strand(at, vec2(0.12, 0.99), 1.90, 0.09));
	float torn = step(0.50, skin.r * 0.6 + skin.b * 0.6);
	float edge = step(v_at.y - low, 0.16 + 0.12 * skin.g);
	if (max(max(web, torn), edge) < 0.5 || open < 0.03) {
		discard;
	}
	vec3 col = mix(deep, wet, clamp(skin.r * 0.9 + skin.b * 0.3 - 0.1, 0.0, 1.0));
	ALBEDO = mix(col * 0.75, col * 1.5, max(web, edge));
	EMISSION = wet * (0.05 + 0.16 * edge + 0.05 * web);
	ROUGHNESS = 0.4;
	SPECULAR = 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
