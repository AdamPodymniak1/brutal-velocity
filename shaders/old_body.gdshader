shader_type spatial;
render_mode world_vertex_coords, cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

global uniform vec3 player_world_pos;

#include "res://shaders/old_caterpillar.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.100, 0.090, 0.086);
uniform vec3 ash_color : source_color = vec3(0.300, 0.296, 0.272);
uniform vec3 moss_color : source_color = vec3(0.110, 0.130, 0.072);
uniform vec3 crease_color : source_color = vec3(0.210, 0.070, 0.058);
uniform vec3 eye_color : source_color = vec3(0.62, 0.62, 0.56);
uniform vec3 mark_color : source_color = vec3(0.46, 0.43, 0.35);
uniform float dead = 0.0;
uniform vec4 holes[4];
uniform int hole_count = 0;
instance uniform int first = 0;

const vec2 EYE_AT = vec2(3.5, 0.7);

varying vec3 v_local;
varying vec3 v_up;
varying float v_d;
varying flat vec3 v_look;
varying flat float v_open;
varying flat float v_seg;
varying float v_hair;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	int nth = INSTANCE_ID + first;
	float seg = true_seg(nth);
	float root = float(nth) * SEG_LEN - slide_on();
	float d = clamp(root + VERTEX.z, 0.0, body_len);
	v_local = VERTEX / GIRTH;
	v_up = NORMAL;
	v_d = d;
	v_seg = seg;
	v_hair = COLOR.g;
	vec3 p;
	vec3 t;
	vec3 u;
	vec3 r;
	body_frame(d, p, t, u, r);
	float size = body_size(d);
	vec2 side = VERTEX.xy * size;
	side += vec2(sin(TIME * 1.3 + seg * 1.7 + VERTEX.x), cos(TIME * 1.1 + seg)) * COLOR.g * COLOR.g * 1.7;
	VERTEX = p + r * side.x + u * side.y + t * -2.4 * COLOR.g * COLOR.g * (1.0 + 0.4 * sin(TIME * 3.1 + seg * 2.0));
	NORMAL = normalize(r * NORMAL.x + u * NORMAL.y - t * NORMAL.z);
	vec3 ep;
	vec3 et;
	vec3 eu;
	vec3 er;
	body_frame(root + EYE_AT.x * GIRTH, ep, et, eu, er);
	float flank = v_local.x < 0.0 ? -1.0 : 1.0;
	vec3 eye = ep + (er * flank * 7.2 + eu * EYE_AT.y) * GIRTH;
	vec3 to = player_world_pos + vec3(0.0, 1.4, 0.0) - eye;
	float near = 1.0 - smoothstep(90.0, 230.0, length(to));
	float blink = step(0.05, fract(TIME * (0.07 + 0.05 * hash11(seg + 4.0)) + hash11(seg * 3.1 + flank)));
	v_open = near * mix(0.12, 1.0, blink) * (1.0 - dead);
	vec3 way = normalize(to);
	v_look = vec3(-dot(way, et), dot(way, eu), flank);
	if (root > body_len) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

void fragment() {
	for (int i = 0; i < hole_count; i++) {
		vec2 off = vec2(v_d - holes[i].x, v_local.y * GIRTH - holes[i].y) / holes[i].zw;
		if (dot(off, off) < 1.0 && v_local.x > 1.0) {
			discard;
		}
	}
	vec3 w = abs(normalize(v_up));
	vec3 on = vec3(v_local.xy * GIRTH, v_d);
	vec2 flat_at = w.y > max(w.x, w.z) ? on.xz : (w.x > w.z ? on.zy : on.xy);
	vec2 at = CHUNK(flat_at, 3.0);
	vec2 gx = dFdx(flat_at);
	vec2 gy = dFdy(flat_at);
	vec4 skin = TONES(textureGrad(skin_tex, at * 0.031, gx * 0.031, gy * 0.031), 6.0);
	vec4 fine = TONES(textureGrad(skin_tex, at * 0.147 + 0.31, gx * 0.147, gy * 0.147), 5.0);
	vec4 dust = textureGrad(skin_tex, at * 0.0067 + 0.7, gx * 0.0067, gy * 0.0067);
	float fold = COLOR.a;
	float top = smoothstep(0.15, 0.85, normalize(v_up).y);
	vec3 col = mix(skin_color * (0.55 + 1.1 * skin.g), crease_color * (0.5 + 0.7 * skin.r), fold * 0.75);
	float ash = smoothstep(0.42, 0.80, dust.g * 0.65 + fine.g * 0.35 + top * 0.22) * mix(0.50, 0.90, top);
	col = mix(col, ash_color * (0.55 + 0.7 * fine.r), ash * (1.0 - fold * 0.6));
	float moss = smoothstep(0.56, 0.70, dust.r * 0.5 + skin.b * 0.5) * smoothstep(0.1, 0.7, top) * step(0.42, fine.r);
	col = mix(col, moss_color * (0.6 + 0.9 * fine.g), moss * 0.85);
	float scar = smoothstep(0.035, 0.0, abs(dust.b - 0.5)) * step(0.55, dust.r);
	col = mix(col, vec3(0.30, 0.165, 0.150) * (0.7 + 0.5 * fine.r), scar * 0.8);
	vec3 n = FACET(normalize(NORMAL), 0.75);
	float along = fract((v_local.z - 1.05 * abs(v_local.x)) / 7.0 + 0.32);
	float worn = skin.g * 0.45 + fine.r * 0.55;
	float chevron = smoothstep(0.0, 0.03, along) * (1.0 - smoothstep(0.30, 0.35, along)) * step(3.6, v_local.y) * step(abs(v_local.x), 5.4);
	col = mix(col, mark_color * (0.5 + 0.6 * worn), chevron * step(0.50, worn) * 0.75);
	float hairy = step(0.02, v_hair);
	col = mix(col, mix(vec3(0.05, 0.047, 0.045), vec3(0.42, 0.41, 0.37), v_hair * v_hair), hairy);

	vec2 e = v_local.zy - EYE_AT;
	if (hairy < 0.5 && abs(v_local.x) > 5.2 && abs(e.x) < 2.6 && abs(e.y) < 1.9) {
		float bow = 1.0 - pow(abs(e.x) / 1.55, 2.0);
		float lid = max(bow, 0.0) * 0.82 * v_open;
		float rim = max(bow, 0.0) * 0.82 + 0.34;
		float inside = step(abs(e.y), lid) * step(abs(e.x), 1.55);
		float puffy = step(abs(e.y), rim) * step(abs(e.x), 1.9);
		col = mix(col, crease_color * (0.7 + 0.7 * fine.g), puffy * 0.8);
		vec2 iris = e - vec2(clamp(v_look.x * 1.3, -0.75, 0.75), clamp(v_look.y * 0.9, -0.3, 0.3));
		float ball = length(iris);
		vec3 white = eye_color * (0.62 + 0.5 * skin.g) * (1.0 - 0.45 * smoothstep(0.5, 1.5, abs(e.x)));
		white = mix(white, vec3(0.34, 0.13, 0.11), step(0.72, fine.g) * 0.5);
		white = mix(white, vec3(0.30, 0.32, 0.32) * (0.7 + 0.5 * fine.r), step(ball, 0.50));
		white = mix(white, vec3(0.035, 0.040, 0.045), step(ball, 0.24));
		col = mix(col, white, inside);
		n = mix(n, normalize(NORMAL), inside);
	}
	ALBEDO = col;
	NORMAL = n;
	ROUGHNESS = 1.0;
}
