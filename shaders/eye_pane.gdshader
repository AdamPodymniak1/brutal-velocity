shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 day : source_color = vec3(0.70, 0.66, 0.54);
uniform vec3 amber : source_color = vec3(0.50, 0.29, 0.12);
uniform vec3 size = vec3(17.0, 14.0, 5.0);
uniform float cell = 2.3;
uniform float clear = 0.0;

varying vec3 v_out;

vec4 facet(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return vec4(p - g, max(dot(q, normalize(r)), q.x), dot(p - g, vec2(12.9898, 78.233)));
}

void vertex() {
	v_out = VERTEX;
}

void fragment() {
	vec3 o = normalize(v_out);
	vec2 at = floor(o.xy * size.xy * 7.0) / 7.0;
	vec4 f = facet(o.xy * size.xy / cell);
	float edge = length(o.xy);
	float seed = fract(sin(f.w) * 43758.5453);
	float rim = step(0.445, f.z);
	float whole = length(f.xy * cell / size.xy);
	if (rim < 0.5 && whole < 0.80 && clear > 0.15 + seed * 0.80) {
		discard;
	}
	float shade = floor(texture(skin_tex, at * 0.021).r * 5.0) / 5.0;
	vec3 col = mix(amber, day, clamp(0.25 + 0.6 * shade, 0.0, 1.0)) * (0.62 + 0.42 * seed);
	col = mix(col, vec3(0.34, 0.24, 0.13), clear * 0.6);
	col = mix(col, vec3(0.045, 0.016, 0.012), rim);
	float vein = step(abs(texture(skin_tex, at * 0.036).g - 0.5), 0.03);
	col = mix(col, vec3(0.24, 0.028, 0.020), vein * 0.6 * step(0.45, edge));
	col *= 1.0 - 0.7 * smoothstep(0.80, 0.99, edge);
	ALBEDO = col;
}
