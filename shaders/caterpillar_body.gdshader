shader_type spatial;
render_mode world_vertex_coords, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;

#include "res://shaders/caterpillar_path.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.034, 0.030, 0.031);
uniform vec3 crease_color : source_color = vec3(0.115, 0.030, 0.026);
uniform vec3 eye_color : source_color = vec3(0.66, 0.60, 0.44);
uniform vec3 mark_color : source_color = vec3(0.60, 0.53, 0.40);
uniform vec2 runs[8];
uniform float dead = 0.0;

const vec2 EYE_AT = vec2(3.5, 0.7);

varying vec3 v_local;
varying flat vec3 v_look;
varying flat float v_open;
varying flat float v_seg;
varying float v_hair;
varying float v_mark;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	float seg = true_seg(INSTANCE_ID);
	float root = float(INSTANCE_ID) * SEG_LEN - slide_on();
	float d = clamp(root + VERTEX.z, 0.0, body_len);
	v_local = VERTEX;
	v_seg = seg;
	v_hair = COLOR.g;
	vec3 p;
	vec3 t;
	vec3 u;
	vec3 r;
	body_frame(d, p, t, u, r);
	float size = body_size(d) * mix(1.0, body_pulse(d), 1.0 - 0.6 * COLOR.b);
	vec2 side = VERTEX.xy * size;
	side += vec2(sin(TIME * 2.1 + seg * 1.7 + VERTEX.x), cos(TIME * 1.7 + seg)) * COLOR.g * COLOR.g * 0.30;
	VERTEX = p + r * side.x + u * side.y;
	NORMAL = normalize(r * NORMAL.x + u * NORMAL.y - t * NORMAL.z);
	vec3 ep;
	vec3 et;
	vec3 eu;
	vec3 er;
	body_frame(root + EYE_AT.x, ep, et, eu, er);
	float flank = v_local.x < 0.0 ? -1.0 : 1.0;
	vec3 eye = ep + er * flank * 7.2 + eu * EYE_AT.y;
	vec3 to = player_world_pos + vec3(0.0, 1.4, 0.0) - eye;
	float near = 1.0 - smoothstep(9.0, 30.0, length(to));
	float blink = step(0.045, fract(TIME * (0.13 + 0.09 * hash11(seg + 4.0)) + hash11(seg * 3.1 + flank)));
	v_open = near * mix(0.25, 1.0, blink) * (1.0 - dead);
	vec3 way = normalize(to);
	v_look = vec3(-dot(way, et), dot(way, eu), flank);
	float here = head_s - d;
	v_mark = 0.0;
	for (int i = 0; i < 8; i++) {
		v_mark = max(v_mark, smoothstep(runs[i].x - 16.0, runs[i].x + 4.0, here) * (1.0 - smoothstep(runs[i].y - 4.0, runs[i].y + 10.0, here)));
	}
	if (root > body_len) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

float skin_height(vec2 uv) {
	return texture(skin_tex, uv).r;
}

void fragment() {
	vec2 uv = vec2(UV.x * 6.0, (v_seg + UV.y) * 1.15);
	vec4 skin = texture(skin_tex, uv);
	vec4 fine = texture(skin_tex, uv * 3.7 + 0.31);
	float fold = COLOR.a;
	vec3 col = mix(skin_color * (0.55 + 1.1 * skin.g), crease_color * (0.5 + 0.7 * skin.r), fold * 0.75);
	float h = skin.r * 0.75 + fine.r * 0.25;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	n = normalize(abs(det) * n - clamp(grad, vec3(-abs(det) * 6.0), vec3(abs(det) * 6.0)) * 0.16);
	float rough = mix(0.30, 0.62, skin.g) + 0.2 * fold;
	float along = fract((v_local.z - 1.05 * abs(v_local.x)) / SEG_LEN + 0.32);
	float worn = skin.g * 0.55 + fine.r * 0.45;
	float chevron = smoothstep(0.0, 0.05, along) * (1.0 - smoothstep(0.34, 0.40, along)) * step(3.6, v_local.y) * step(abs(v_local.x), 5.4);
	chevron *= mix(0.10, 1.0, v_mark) * step(mix(0.62, 0.24, v_mark), worn);
	col = mix(col, mark_color * (0.55 + 0.6 * worn), chevron);
	rough = mix(rough, 0.8, chevron);
	float hairy = step(0.02, v_hair);
	col = mix(col, vec3(0.012, 0.011, 0.012), hairy);
	rough = mix(rough, 0.72, hairy);

	vec2 e = v_local.zy - EYE_AT;
	if (hairy < 0.5 && abs(v_local.x) > 5.2 && abs(e.x) < 2.6 && abs(e.y) < 1.9) {
		float bow = 1.0 - pow(abs(e.x) / 1.55, 2.0);
		float lid = max(bow, 0.0) * 0.82 * v_open;
		float rim = max(bow, 0.0) * 0.82 + 0.34;
		float inside = step(abs(e.y), lid) * step(abs(e.x), 1.55);
		float puffy = step(abs(e.y), rim) * step(abs(e.x), 1.9);
		col = mix(col, crease_color * (0.8 + 0.6 * skin.g), puffy * 0.8);
		vec2 iris = e - vec2(clamp(v_look.x * 1.3, -0.75, 0.75), clamp(v_look.y * 0.9, -0.3, 0.3));
		float ball = length(iris);
		vec3 white = eye_color * (0.62 + 0.5 * skin.g) * (1.0 - 0.45 * smoothstep(0.5, 1.5, abs(e.x)));
		white = mix(white, vec3(0.30, 0.05, 0.04), step(0.74, fine.g) * 0.55);
		white = mix(white, vec3(0.17, 0.11, 0.05), step(ball, 0.46));
		white = mix(white, vec3(0.004), step(ball, 0.22));
		col = mix(col, white, inside);
		rough = mix(rough, 0.12, inside);
		n = mix(n, normalize(NORMAL), inside);
	}
	ALBEDO = col;
	EMISSION = mark_color * chevron * v_mark * 0.10;
	NORMAL = n;
	ROUGHNESS = clamp(rough, 0.1, 1.0);
	SPECULAR = mix(0.55, 0.2, hairy);
	RIM = 0.22 * (1.0 - hairy);
	RIM_TINT = 0.1;
}
