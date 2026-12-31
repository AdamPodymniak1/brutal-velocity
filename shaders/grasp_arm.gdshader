shader_type spatial;
render_mode diffuse_lambert, specular_disabled, skip_vertex_transform;

uniform sampler2D joints : filter_nearest, repeat_disable;
uniform sampler2D skin : source_color, filter_nearest_mipmap, repeat_enable;
uniform int joint_count = 8;
uniform float glow = 0.05;
uniform float cap = 0.80;
uniform float clear_near = 0.0;
varying float seed;
varying float knob;
varying float depth;

vec4 joint(int row, int k) {
	return texelFetch(joints, ivec2(clamp(k, 0, joint_count - 1), row), 0);
}

vec4 along(int row, float t) {
	float s = clamp(t, 0.0, 0.9999) * float(joint_count - 1);
	int k = int(s);
	return mix(joint(row, k), joint(row, k + 1), s - float(k));
}

void vertex() {
	int row = INSTANCE_ID;
	seed = INSTANCE_CUSTOM.x;
	float t = VERTEX.y;
	vec4 here = along(row, t);
	vec3 way = along(row, min(t + 0.05, 1.0)).xyz - along(row, max(t - 0.05, 0.0)).xyz;
	float len = length(way);
	way = len > 0.0001 ? way / len : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(way, vec3(0.31 + seed * 0.2, 0.17, 0.93)));
	vec3 up = cross(side, way);
	vec3 round_way = side * VERTEX.x + up * VERTEX.z;
	float lump = 1.0 + 0.10 * sin(t * 31.0 + seed * 40.0) + 0.05 * sin(t * 77.0 + seed * 9.0);
	vec4 spot = VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(here.xyz + round_way * here.w * lump, 1.0)).xyz, 1.0);
	VERTEX = spot.xyz;
	depth = length(spot.xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(round_way, 0.0)).xyz);
	UV = vec2(UV.x, t);
	knob = here.w;
}

void fragment() {
	vec2 at = vec2(floor((UV.x + seed) * 24.0) / 24.0, floor((UV.y * 3.0 + seed * 5.0) * 32.0) / 32.0);
	vec3 col = texture(skin, at).rgb;
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (knob < 0.004 || depth < clear_near && depth / clear_near < grain) {
		discard;
	}
	float edge = clamp(dot(NORMAL, normalize(-VERTEX)), 0.0, 1.0);
	float tone = floor((0.34 + 0.72 * edge) * 6.0 + grain * 0.8) / 6.0;
	ALBEDO = col * tone;
	EMISSION = col * tone * glow;
	ROUGHNESS = 0.8;
}

void light() {
	vec3 beam = (0.25 + 0.75 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR / PI;
	float power = max(beam.r, max(beam.g, beam.b));
	vec3 hue = beam / max(power, 0.0001);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(vec3(1.0), hue, 0.45) * (1.0 - exp(-power * 1.5)) * cap);
}
