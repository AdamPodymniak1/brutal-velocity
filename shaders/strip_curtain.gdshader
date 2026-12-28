shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 plastic : source_color = vec3(0.50, 0.47, 0.34);
uniform vec3 band : source_color = vec3(0.50, 0.13, 0.09);
uniform float drop_len = 7.0;
uniform vec3 hit_pos = vec3(0.0, -9999.0, 0.0);
uniform float hit_dir = 1.0;
uniform float hit_age = 99.0;

varying float v_down;
varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[ip.y * 4 + ip.x] + 0.5) / 16.0;
}

void vertex() {
	v_down = clamp(-VERTEX.y / drop_len, 0.0, 1.0);
	v_seed = INSTANCE_CUSTOM.r;
	float far = length(MODEL_MATRIX[3].xz - hit_pos.xz);
	float near = exp(-far * far / 2.4) + 0.10 * exp(-far * 0.35);
	float wave = smoothstep(0.0, 0.07, hit_age) * exp(-1.6 * hit_age) * cos(hit_age * 5.2 - far * 0.9);
	float swing = hit_dir * near * wave * pow(v_down, 1.4) * 2.3 * (0.8 + 0.4 * v_seed);
	swing += sin(TIME * (0.7 + v_seed * 0.5) + v_seed * 40.0) * 0.035 * v_down * v_down;
	VERTEX.z += swing;
	VERTEX.y += min(abs(swing) * 0.32, 0.9) * v_down;
	VERTEX.x += sin(v_seed * 90.0) * 0.03 * v_down;
}

void fragment() {
	float up = (1.0 - v_down) * drop_len;
	vec2 cell = floor(vec2(UV.x * 10.0, up * 24.0));
	float speck = hash21(cell + v_seed * 71.0);
	float streak = hash21(vec2(cell.x, floor(v_seed * 512.0)));
	if (up < 0.05 + 0.16 * hash21(vec2(floor(UV.x * 5.0), v_seed * 33.0))) {
		discard;
	}
	float dirt = smoothstep(1.7, 0.0, up) * 0.55 + streak * 0.22 + step(0.90, speck) * 0.25;
	vec3 col = mix(plastic * (0.82 + 0.36 * v_seed), vec3(0.13, 0.10, 0.07), clamp(dirt, 0.0, 0.85));
	float rim = step(0.92, UV.x) + step(UV.x, 0.08);
	col = mix(col, plastic * 1.35, rim * 0.35);
	float solid = 0.46 + 0.22 * dirt + rim * 0.20;
	float in_band = step(1.30, up) * step(up, 1.85) * step(0.16, speck);
	float slant = step(0.5, fract((UV.x * 0.42 + up) * 1.8 + 0.1));
	col = mix(col, mix(vec3(0.70, 0.65, 0.52), band, slant) * (0.72 + 0.32 * speck), in_band);
	solid = max(solid, in_band * 0.92);
	float gap = length(VERTEX);
	solid *= mix(0.30, 1.0, smoothstep(0.5, 3.4, gap));
	if (bayer4(FRAGCOORD.xy) > solid) {
		discard;
	}
	ALBEDO = col;
	ROUGHNESS = 0.46 + 0.4 * dirt;
	SPECULAR = 0.4;
}
