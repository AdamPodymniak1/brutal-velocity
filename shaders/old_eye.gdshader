shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.060, 0.022, 0.018);
uniform vec3 shine : source_color = vec3(0.34, 0.30, 0.22);
uniform float cells = 34.0;
uniform float dead = 0.0;

varying vec3 v_out;
varying vec3 v_way;

vec4 facet(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = p - g;
	vec2 q = abs(g);
	return vec4(g, max(dot(q, normalize(r)), q.x), dot(id, vec2(12.9898, 78.233)));
}

void vertex() {
	v_out = normalize(VERTEX);
	v_way = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz);
}

void fragment() {
	vec3 o = normalize(v_out);
	vec2 ball = vec2(atan(o.x, o.z), asin(clamp(o.y, -1.0, 1.0))) * cells / 3.14159;
	vec4 f = facet(ball);
	vec2 centre = (ball - f.xy) * 3.14159 / cells;
	vec3 axis = vec3(sin(centre.x) * cos(centre.y), sin(centre.y), cos(centre.x) * cos(centre.y));
	float rim = step(0.43, f.z);
	float look = dot(axis, normalize(v_way));
	float pupil = smoothstep(0.955, 0.985, look) + 0.55 * smoothstep(0.012, 0.0, abs(look - 0.86)) * step(0.4, fract(sin(f.w) * 43758.5));
	float glint = pow(fract(sin(f.w) * 9187.3), 3.0);
	vec3 col = mix(deep * (0.6 + 0.9 * glint), shine * (0.5 + 0.7 * glint), smoothstep(-0.2, 1.0, look) * 0.75);
	col = mix(col, vec3(0.004), clamp(pupil, 0.0, 1.0) * (1.0 - dead));
	col = mix(col, vec3(0.012, 0.010, 0.010), rim);
	ALBEDO = mix(col, vec3(0.30, 0.31, 0.30) * (0.6 + 0.5 * glint), dead * (1.0 - rim) * 0.8);
	NORMAL = FACET(normalize(NORMAL), 0.6);
	ROUGHNESS = 1.0;
}
