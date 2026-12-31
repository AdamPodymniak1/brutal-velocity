shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 deep : source_color = vec3(0.115, 0.008, 0.010);
uniform vec3 wet : source_color = vec3(0.36, 0.020, 0.018);
uniform vec3 fat : source_color = vec3(0.62, 0.30, 0.20);
uniform float tall = 1.0;

varying float v_grow;
varying float v_sheet;
varying float v_seed;
varying vec2 v_flat;

void vertex() {
	float grow = INSTANCE_CUSTOM.x;
	float seed = INSTANCE_CUSTOM.y;
	float t = UV.y;
	v_grow = grow;
	v_seed = seed;
	v_sheet = UV2.y;
	v_flat = VERTEX.xz;
	if (UV2.y > 0.5) {
		float wide = smoothstep(0.0, 0.8, grow);
		VERTEX.xz *= wide;
		VERTEX.y = 0.018 + 0.02 * fract(seed * 7.0) + 0.012 * sin(TIME * 5.0 + seed * 20.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		float own = UV2.x;
		float rise = smoothstep(1.0, 1.22, grow - own * 0.05);
		float hair = smoothstep(0.35, 1.0, grow) * 0.10 * (0.5 + 0.5 * sin(TIME * 23.0 + own * 31.0 + seed * 9.0));
		float high = (rise * (0.72 + 0.42 * own) + hair) * tall;
		float thin = mix(1.0, 0.18, t) * smoothstep(0.2, 0.9, grow);
		vec2 lash = vec2(sin(TIME * (5.0 + own * 4.0) + own * 30.0 + seed * 40.0 + t * 3.4), cos(TIME * (4.4 + own * 3.0) + own * 17.0 + seed * 23.0 + t * 3.0));
		VERTEX.xz = COLOR.xy * 2.0 - 1.0 + (VERTEX.xz * thin) + lash * t * t * (0.16 + 0.24 * rise);
		VERTEX.y = t * high;
	}
}

void fragment() {
	float run = UV.y * 3.0 - TIME * 1.1 + v_seed * 5.0;
	vec4 a = texture(skin_tex, vec2(floor(UV.x * 8.0) / 8.0 * 0.45, floor(run * 9.0) / 9.0 * 0.14));
	vec3 col = mix(deep, wet, clamp(a.r * 1.1, 0.0, 1.0));
	float warn = smoothstep(0.02, 0.5, v_grow) * (1.0 - smoothstep(1.0, 1.1, v_grow));
	float beat = 0.5 + 0.5 * sin(TIME * mix(9.0, 26.0, clamp(v_grow, 0.0, 1.0)));
	if (v_sheet > 0.5) {
		vec2 at = floor(v_flat * 13.0) / 13.0;
		float r = length(at);
		vec4 n = texture(skin_tex, at * 0.21 + v_seed);
		vec4 m = texture(skin_tex, at * 0.62 + v_seed * 3.0 - normalize(at + 0.001) * TIME * 0.05);
		float vein = abs(sin(atan(at.y, at.x) * 5.0 + r * 4.0 + n.r * 6.0 + v_seed * 20.0));
		if (r + n.r * 0.75 > 1.62 || (vein > 0.62 + 0.5 * smoothstep(0.7, 1.2, v_grow) && r > 0.35)) {
			discard;
		}
		col = mix(deep, wet, m.r * 1.1);
		col = mix(col, fat, step(0.72, m.g) * 0.35);
	}
	col *= mix(0.45, 1.0, smoothstep(0.0, 0.55, v_sheet > 0.5 ? 1.0 : UV.y));
	ALBEDO = col;
	EMISSION = wet * (0.08 + warn * (0.60 + 0.85 * beat)) + wet * 0.05 * smoothstep(1.0, 1.2, v_grow);
	ROUGHNESS = 0.32;
	SPECULAR = 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
