shader_type spatial;
render_mode world_vertex_coords, cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

#include "res://shaders/caterpillar_path.gdshaderinc"

const float STRIDE = 8.0;
const float UPPER = 8.2;
const float LOWER = 9.8;
const vec2 HIP = vec2(5.7, -3.2);

uniform sampler2D plant_tex : filter_nearest, repeat_disable;
uniform int plant_count = 2;
uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.105, 0.097, 0.097);
uniform vec3 crease_color : source_color = vec3(0.180, 0.052, 0.044);
uniform float curl = 0.0;

varying float v_joint;

vec4 plant(int m, int side, int row) {
	int k = clamp(m * 2 + side, 0, plant_count - 1);
	return texelFetch(plant_tex, ivec2(k % PATH_WIDE, (k / PATH_WIDE) * 2 + row), 0);
}

void vertex() {
	int side_i = INSTANCE_ID % 2;
	int nth = INSTANCE_ID / 2;
	int k = int(true_seg(nth));
	float side = side_i == 0 ? -1.0 : 1.0;
	float d = (float(nth) + 0.5) * SEG_LEN - slide_on();
	float size = max(body_size(d) * smoothstep(2.0, 8.0, d), 0.01);
	vec3 p;
	vec3 t;
	vec3 u;
	vec3 r;
	body_frame(d, p, t, u, r);
	vec3 hip = p + (r * side * HIP.x + u * HIP.y) * size;

	float ph = 0.25 * float((k + side_i * 2) % 4);
	float g = (head_s - d) / STRIDE + ph;
	float n = floor(g);
	float f = g - n;
	int m = int(round((n + 0.5 - ph) * 4.0));
	vec4 a = plant(m, side_i, 0);
	vec4 b = plant(m + 4, side_i, 0);
	vec3 na = plant(m, side_i, 1).xyz;
	vec3 nb = plant(m + 4, side_i, 1).xyz;
	float sw = smoothstep(0.60, 0.98, f);
	vec3 loose = hip + r * side * (3.4 + 2.2 * sin(gait * 0.55 + float(k) * 0.9)) * size - u * (9.6 + 2.4 * sin(gait * 0.7 + float(k) * 1.7 + side)) * size + t * 4.2 * sin(gait * 0.6 + float(k) * 0.8 + side * 1.4) + t * 0.7 * sin(TIME * 2.3 + float(k) * 2.1);
	vec3 fa = mix(loose, a.xyz, a.w);
	vec3 fb = mix(loose, b.xyz, b.w);
	vec3 foot = mix(fa, fb, sw) + normalize(mix(na, nb, sw) + u * 0.001) * sin(sw * PI) * 3.4;
	vec3 face = normalize(mix(mix(u, na, a.w), mix(u, nb, b.w), sw) + u * 0.001);
	vec3 folded = hip + (r * side * 1.6 - u * 3.8) * size + t * 1.5 * sin(float(k) * 2.3);
	foot = mix(foot, folded, curl);

	float la = UPPER * size;
	float lb = LOWER * size;
	vec3 to = foot - hip;
	float dist = clamp(length(to), abs(la - lb) + 0.4, la + lb - 0.08);
	vec3 dir = normalize(to);
	foot = hip + dir * dist;
	vec3 pole = r * side * 0.75 + u * 1.0 - t * 0.25;
	pole = normalize(pole - dir * dot(pole, dir));
	float ca = clamp((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0);
	vec3 knee = hip + dir * la * ca + pole * la * sqrt(1.0 - ca * ca);

	float bone = floor(COLOR.r * 2.0 + 0.5);
	vec3 y;
	vec3 at;
	vec3 z = normalize(cross(dir, pole));
	if (bone < 0.5) {
		y = normalize(knee - hip);
		at = hip;
	} else if (bone < 1.5) {
		y = normalize(foot - knee);
		at = knee;
	} else {
		y = face;
		vec3 out_dir = r * side - y * dot(r * side, y);
		z = normalize(cross(normalize(out_dir + t * 0.35), y));
		at = foot;
	}
	vec3 x = normalize(cross(y, z));
	z = cross(x, y);
	v_joint = COLOR.g;
	VERTEX = at + (x * VERTEX.x + y * VERTEX.y + z * VERTEX.z) * size;
	NORMAL = normalize(x * NORMAL.x + y * NORMAL.y + z * NORMAL.z);
	if (d > body_len - 10.0) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

void fragment() {
	vec4 skin = TONES(CHUNK_TEX(skin_tex, UV, 64.0), 6.0);
	ALBEDO = mix(skin_color * (0.5 + 1.1 * skin.g), crease_color, v_joint * 0.7);
	NORMAL = FACET(normalize(NORMAL), 0.75);
	ROUGHNESS = 1.0;
}
