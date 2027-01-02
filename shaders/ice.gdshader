shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D cracks : filter_nearest_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.150, 0.270, 0.330);
uniform vec3 body : source_color = vec3(0.360, 0.530, 0.600);
uniform vec3 frost : source_color = vec3(0.760, 0.860, 0.910);
uniform float tile = 0.14;
uniform float thick = 0.9;
uniform float frosty : hint_range(0.0, 1.0) = 0.35;
uniform float webbed : hint_range(0.0, 1.0) = 0.6;
uniform bool moves = false;
global uniform vec3 world_drift;
uniform float snow_top : hint_range(0.0, 1.0) = 0.0;
instance uniform float strain : hint_range(0.0, 1.0) = 0.0;
instance uniform vec3 seed = vec3(0.0);

varying vec3 at;
varying vec3 out_way;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = moves ? VERTEX + seed : world - world_drift;
	out_way = moves ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(out_way);
	vec3 a = abs(n);
	vec3 look = normalize(world - CAMERA_POSITION_WORLD);
	if (moves) {
		look = normalize((inverse(mat3(MODEL_MATRIX)) * look));
	}
	vec2 p;
	vec2 slip;
	if (a.y > 0.6) {
		p = at.xz;
		slip = look.xz;
	} else if (a.x > a.z) {
		p = at.zy;
		slip = look.zy;
	} else {
		p = at.xy;
		slip = look.xy;
	}
	slip /= max(abs(dot(look, n)), 0.30);
	vec4 top = texture(cracks, p * tile);
	vec4 low = texture(cracks, (p + slip * thick * 0.55) * tile * 0.82 + 0.37);
	vec4 far = texture(cracks, (p + slip * thick * 1.5) * tile * 0.61 + 0.71);
	float murk = far.b * 0.65 + low.a * 0.35;
	vec3 col = mix(deep, body, smoothstep(0.18, 0.86, murk));
	col = mix(col, frost * 0.72, (low.r * 0.55 + low.g * 0.35) * webbed);
	col = mix(col, frost * 0.50, far.r * 0.30 * webbed);
	float rime = smoothstep(1.0 - frosty, 1.12 - frosty * 0.4, top.b * 0.72 + top.a * 0.42);
	col = mix(col, frost, rime * 0.72);
	col = mix(col, frost, (top.r * 0.75 + top.g * 0.45) * webbed);
	float web = max(texture(cracks, p * tile * 1.9 + 0.13).r, texture(cracks, p * tile * 3.1 + 0.5).g);
	col = mix(col, vec3(0.93, 0.97, 1.0), step(1.0 - strain * 0.94, web + top.a * 0.35) * step(0.02, strain) * step(0.12, web));
	float rim = pow(1.0 - abs(dot(look, n)), 3.0);
	col = mix(col, frost, rim * 0.34);
	float cap = snow_top * smoothstep(0.55, 0.85, n.y) * smoothstep(0.42, 0.52, top.b * 0.6 + top.a * 0.5);
	col = mix(col, vec3(0.74, 0.83, 0.93), cap);
	ALBEDO = col;
	ROUGHNESS = mix(0.16, 0.85, max(max(rime, cap), strain * 0.5));
	SPECULAR = 0.62;
	EMISSION = body * 0.045;
}
