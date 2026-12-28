shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 skin_color : source_color = vec3(0.036, 0.031, 0.032);
uniform vec3 crease_color : source_color = vec3(0.12, 0.030, 0.026);

varying vec3 v_at;
varying vec3 v_up;

void vertex() {
	v_at = VERTEX;
	v_up = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(v_up)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 s = texture(skin_tex, v_at.zy * 0.13) * w.x + texture(skin_tex, v_at.xz * 0.13) * w.y + texture(skin_tex, v_at.xy * 0.13) * w.z;
	vec4 f = texture(skin_tex, v_at.zy * 0.47) * w.x + texture(skin_tex, v_at.xz * 0.47) * w.y + texture(skin_tex, v_at.xy * 0.47) * w.z;
	float h = s.r * 0.7 + f.r * 0.3;
	float wrinkle = smoothstep(0.34, 0.10, h);
	ALBEDO = mix(skin_color * (0.5 + 1.2 * s.g), crease_color * 0.7, wrinkle * 0.7);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * n - clamp(grad, vec3(-abs(det) * 5.0), vec3(abs(det) * 5.0)) * 0.22);
	ROUGHNESS = mix(0.30, 0.60, s.g) + wrinkle * 0.2;
	SPECULAR = 0.55;
	RIM = 0.22;
	RIM_TINT = 0.1;
}
