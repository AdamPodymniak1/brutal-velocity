shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx, skip_vertex_transform;

uniform sampler2D joints : filter_nearest, repeat_disable;
uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform int joint_count = 8;
uniform vec3 deep : source_color = vec3(0.115, 0.008, 0.010);
uniform vec3 wet : source_color = vec3(0.46, 0.030, 0.026);
uniform vec3 fat : source_color = vec3(0.62, 0.30, 0.20);
uniform vec3 rubber : source_color = vec3(0.030, 0.028, 0.030);
uniform vec3 copper : source_color = vec3(0.62, 0.25, 0.10);
uniform float flow = 1.0;
uniform float hurt = 0.0;
uniform float glow = 0.05;
uniform float swell = 1.0;
uniform float clear_near = 0.0;
uniform float low = 4.0;
uniform float lid = 11.4;
uniform float peak = 16.3;
uniform float bow = 0.0;
uniform float open = 1.0;
uniform float reach = 25.4;

varying float v_wire;
varying float v_seed;
varying float v_near;

vec4 joint(int row, int k) {
	vec4 j = texelFetch(joints, ivec2(clamp(k, 0, joint_count - 1), row), 0);
	float r = mix(1.0, reach, j.x) * mix(0.35, 1.0, smoothstep(0.2, 1.0, open));
	float top = mix(lid, peak, smoothstep(9.8, 11.0, r));
	float foot = mix(top, low, smoothstep(0.0, 1.0, open));
	float f = clamp((r - 1.0) / 19.2, 0.0, 1.3);
	float beat = TIME * 3.1 + j.x * 9.0 + j.y * 5.0;
	float hang = 0.30 * sin(j.x * 40.0) * (1.0 - j.y) * step(0.02, j.y);
	vec3 p = vec3(j.z + 0.16 * sin(beat), mix(foot, top, j.y) - hang + 0.06 * sin(beat * 1.7), r);
	float a = -bow * f * f;
	return vec4(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a), j.w * smoothstep(0.0, 0.25, open));
}

vec4 along(int row, float t) {
	float s = clamp(t, 0.0, 0.9999) * float(joint_count - 1);
	int k = int(s);
	float f = s - float(k);
	vec4 a = joint(row, k - 1);
	vec4 b = joint(row, k);
	vec4 c = joint(row, k + 1);
	vec4 d = joint(row, k + 2);
	return b + 0.5 * f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a)));
}

void vertex() {
	int row = INSTANCE_ID;
	float seed = INSTANCE_CUSTOM.x;
	float wire = INSTANCE_CUSTOM.y;
	float t = VERTEX.y;
	vec4 here = along(row, t);
	vec4 ahead = along(row, min(t + 0.02, 1.0));
	vec4 back = along(row, max(t - 0.02, 0.0));
	vec3 way = ahead.xyz - back.xyz;
	float len = length(way);
	way = len > 0.0001 ? way / len : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(way, vec3(0.31 + seed * 0.2, 0.17, 0.93)));
	vec3 up = cross(side, way);
	float strand = UV2.x;
	float a = strand * 2.0944 + t * (9.0 + 7.0 * seed) * (wire > 0.5 ? 0.0 : 1.0) + seed * 6.28;
	float pulse = 1.0 + 0.20 * sin(t * 21.0 - TIME * 7.0 * flow + seed * 40.0) + 0.12 * sin(t * 47.0 + seed * 9.0 - TIME * 11.0 * flow);
	float girth = max(here.w, 0.0) * swell;
	float ends = smoothstep(0.0, 0.05, t) * 0.7 + 0.3;
	vec3 core = here.xyz + (side * cos(a) + up * sin(a)) * girth * (wire > 0.5 ? 0.0 : 0.62);
	vec3 out_way = side * VERTEX.x + up * VERTEX.z;
	vec3 at = core + out_way * girth * (wire > 0.5 ? 0.42 : 0.60 * pulse) * ends;
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(out_way, 0.0)).xyz);
	UV = vec2(UV.x + strand * 0.37 + seed * 3.0, t);
	v_wire = wire;
	v_seed = seed;
	v_near = here.w;
}

void fragment() {
	float far = length(VERTEX);
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (far < clear_near + 1.3 && smoothstep(clear_near, clear_near + 1.3, far) < grain + 0.02) {
		discard;
	}
	float run = UV.y * 7.0 - TIME * 0.55 * flow * (0.7 + 0.6 * v_seed);
	vec2 at = vec2(floor(UV.x * 10.0) / 10.0, floor(run * 14.0) / 14.0);
	vec4 a = texture(skin_tex, vec2(at.x * 0.45, at.y * 0.10 + v_seed));
	vec4 b = texture(skin_tex, vec2(at.x * 1.3 + 0.3, at.y * 0.42 + v_seed * 2.0));
	float fibre = 0.5 + 0.5 * sin((UV.x * 18.8 + run * 0.9 + a.r * 3.0) * 2.0);
	vec3 col = mix(deep, wet, clamp(a.r * 0.75 + b.r * 0.45 - 0.10, 0.0, 1.0));
	col = mix(col, deep * 0.5, step(fibre, 0.20) * 0.75);
	col = mix(col, fat * (0.55 + 0.6 * b.g), step(0.66, b.g * 0.55 + a.b * 0.55) * 0.42);
	float beat = pow(max(sin(run * 0.9), 0.0), 10.0);
	float band = step(0.5, fract(UV.y * 26.0));
	vec3 cable = mix(rubber, rubber * 2.4, step(0.86, fract(UV.x * 2.0)));
	cable = mix(cable, copper * (0.5 + 0.7 * b.r), step(0.93, fract(UV.y * 3.0 + v_seed)) * band);
	ALBEDO = mix(col, cable, v_wire);
	ALBEDO = mix(ALBEDO, vec3(0.85, 0.42, 0.30), hurt * (1.0 - v_wire) * 0.55);
	EMISSION = mix(wet * (glow + 0.22 * beat) + vec3(0.7, 0.16, 0.08) * hurt * 0.4, vec3(0.0), v_wire);
	ROUGHNESS = mix(0.28 + 0.25 * b.r, 0.55, v_wire);
	SPECULAR = mix(0.62, 0.3, v_wire);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
