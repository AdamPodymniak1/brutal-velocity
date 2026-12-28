shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, skip_vertex_transform, shadows_disabled;

uniform float now = 0.0;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 d = mat3(VIEW_MATRIX) * MODEL_MATRIX[1].xyz;
	at += d * (0.5 - VERTEX.y);
	vec3 side = normalize(cross(d, at) + vec3(0.00001));
	VERTEX = at + side * VERTEX.x * info.z;
}

float n1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void fragment() {
	float left = info.x - now;
	float beat = floor(now * 26.0) + info.w * 53.0;
	if (left < 0.0 || n1(beat) < 0.28) {
		discard;
	}
	float y = UV.y * 9.0;
	float k = floor(y);
	float f = y - k;
	float ends = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	float bend = mix(n1(k + beat * 3.0), n1(k + 1.0 + beat * 3.0), f) - 0.5;
	float d = abs(UV.x - 0.5 - bend * 0.72 * ends);
	float core = step(d, 0.022);
	float halo = smoothstep(0.16, 0.0, d) * 0.34;
	if (core + halo < 0.03) {
		discard;
	}
	ALBEDO = mix(vec3(0.42, 0.58, 0.86), vec3(1.0, 0.98, 0.92) * 2.2, core);
	ALPHA = clamp(core + halo, 0.0, 1.0);
}
