shader_type spatial;
render_mode world_vertex_coords, cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

#include "res://shaders/old_caterpillar.gdshaderinc"

const float UPPER = 45.0;
const float LOWER = 54.0;
const vec2 HIP = vec2(5.7, -3.2);
const float TOES[5] = float[5](-1.082, -0.454, 0.070, 0.593, 2.059);
const float ANKLE = 1.9;

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.105, 0.094, 0.090);
uniform vec3 crease_color : source_color = vec3(0.19, 0.066, 0.056);
uniform float curl = 0.0;
uniform vec2 bare[4];
instance uniform int first = 0;

varying float v_joint;
varying vec3 v_at;

void vertex() {
	int nth_leg = INSTANCE_ID + first;
	int side_i = nth_leg % 2;
	int nth = nth_leg / 2;
	float side = side_i == 0 ? -1.0 : 1.0;
	float k = true_seg(nth);
	float d = (float(nth) + 0.5) * SEG_LEN - slide_on();
	float size = body_size(d) * smoothstep(12.0, 46.0, d) * smoothstep(90.0, 130.0, body_len - d);
	for (int i = 0; i < 4; i++) {
		size *= max(smoothstep(0.0, 26.0, bare[i].x - d), smoothstep(0.0, 26.0, d - bare[i].y));
	}
	size = max(size, 0.0);
	vec3 p;
	vec3 t;
	vec3 u;
	vec3 r;
	body_frame(d, p, t, u, r);
	vec3 hip = p + (r * side * HIP.x + u * HIP.y) * GIRTH * size;
	float h1 = fract(sin(k * 12.9898 + side * 4.17) * 43758.5453);
	float h2 = fract(sin(k * 78.233 + side * 9.31) * 24634.6345);
	float sway = sin(swim_t * (0.42 + 0.16 * h1) + h2 * 6.2831);
	float drag = sin(swim_t * (0.42 + 0.16 * h1) + h2 * 6.2831 - 1.1);
	float fan = mix(0.34, -0.26, smoothstep(0.0, 260.0, d)) + (h1 - 0.5) * 0.16;
	vec3 way_a = normalize(r * side * (0.86 + 0.12 * h2 + 0.035 * sway) - u * (0.50 + 0.12 * h1) + t * (fan + 0.045 * sway));
	vec3 way_b = normalize(-u - r * side * (0.07 + 0.10 * h1 + 0.025 * drag) - t * (0.17 + 0.15 * h2 + 0.060 * drag));
	way_a = normalize(mix(way_a, r * side * 0.45 - u * 0.4, curl));
	way_b = normalize(mix(way_b, -r * side * 0.9 + u * 0.12 - t * 0.2, curl));
	vec3 knee = hip + way_a * UPPER * size;
	vec3 foot = knee + way_b * LOWER * size;
	float bone = floor(COLOR.r * 2.0 + 0.5);
	vec3 y;
	vec3 at;
	vec3 z = normalize(cross(way_a, way_b));
	vec3 toe_at = VERTEX;
	vec3 toe_n = NORMAL;
	if (bone < 0.5) {
		y = way_a;
		at = hip;
	} else if (bone < 1.5) {
		y = way_b;
		at = knee;
	} else {
		vec3 hang = normalize(mix(way_b, -u - t * (0.10 + 0.05 * drag), 0.75 * (1.0 - curl)));
		y = -hang;
		at = foot;
		z = cross(normalize(t - y * dot(t, y)), y);
		float turn = atan(VERTEX.z, VERTEX.x);
		float toe = TOES[0];
		for (int i = 1; i < 5; i++) {
			toe = abs(TOES[i] - turn) < abs(toe - turn) ? TOES[i] : toe;
		}
		float fold = smoothstep(1.2, 4.2, length(VERTEX.xz)) * (1.24 + 0.14 * sin(toe * 7.0 + h1 * 6.0) + 0.05 * drag);
		vec3 e = vec3(cos(toe), 0.0, sin(toe));
		vec3 w = vec3(-e.z, 0.0, e.x);
		vec3 q = vec3(dot(VERTEX, e), VERTEX.y - ANKLE, dot(VERTEX, w));
		vec3 m = vec3(dot(NORMAL, e), NORMAL.y, dot(NORMAL, w));
		toe_at = e * (q.x * cos(fold) + q.y * sin(fold)) + w * q.z + vec3(0.0, ANKLE - q.x * sin(fold) + q.y * cos(fold), 0.0);
		toe_n = e * (m.x * cos(fold) + m.y * sin(fold)) + w * m.z + vec3(0.0, m.y * cos(fold) - m.x * sin(fold), 0.0);
	}
	vec3 x = normalize(cross(y, z));
	z = cross(x, y);
	v_joint = COLOR.g;
	v_at = VERTEX;
	VERTEX = at + (x * toe_at.x + y * toe_at.y + z * toe_at.z) * size;
	NORMAL = normalize(x * toe_n.x + y * toe_n.y + z * toe_n.z);
	if (size < 0.02) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

void fragment() {
	vec4 skin = TONES(CHUNK_TEX(skin_tex, UV * 1.7, 64.0), 6.0);
	vec4 fine = TONES(CHUNK_TEX(skin_tex, UV * 6.1 + 0.4, 18.0), 5.0);
	ALBEDO = mix(skin_color * (0.5 + 1.0 * skin.g + 0.5 * fine.r), crease_color, v_joint * 0.7);
	NORMAL = FACET(normalize(NORMAL), 0.75);
	ROUGHNESS = 1.0;
}
