shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 stone : source_color = vec3(0.52, 0.55, 0.58);
uniform vec3 rust : source_color = vec3(0.36, 0.21, 0.14);
uniform vec3 snow : source_color = vec3(0.45, 0.53, 0.61);
uniform vec3 shade : source_color = vec3(0.56, 0.64, 0.76);
uniform vec3 key : source_color = vec3(0.68, 0.86, 0.84);
uniform vec3 glow : source_color = vec3(0.10, 0.34, 0.26);
uniform vec3 key_dir = vec3(-0.46, 0.62, 0.64);
uniform bool plain = false;
global uniform vec3 world_drift;
uniform vec3 lamps : source_color = vec3(0.0);
uniform float front_z = -99999.0;
uniform float mist = 0.0;
uniform float dark_from = -60.0;
uniform float dark_to = -420.0;

varying vec3 at;
varying vec3 way;
varying vec4 look;
varying vec2 skin;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - world_drift;
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	look = plain ? vec4(1.0, 0.0, 0.35, 1.0) : COLOR;
	skin = UV;
}

void fragment() {
	vec3 n = normalize(way) * (FRONT_FACING ? 1.0 : -1.0);
	float u = abs(n.x) > abs(n.z) ? at.z : at.x;
	bool drum = look.a < 0.5;
	if (drum) {
		u = atan(n.x, n.z) * 30.0;
	}
	vec2 wall = abs(n.y) > 0.7 ? at.xz : vec2(u, at.y);
	float big = texture(grain, wall / 61.0).r;
	float runs = texture(grain, wall * vec2(0.071, 0.0092)).r;
	float fine = texture(grain, wall / 11.0).r;
	float worn = smoothstep(0.35, 0.75, big * 0.5 + runs * 0.5);
	vec3 col = mix(stone, rust, clamp(look.b + (1.0 - worn) * 0.22 * step(0.05, look.b), 0.0, 1.0));
	float tears = smoothstep(0.42, 0.62, texture(grain, wall * vec2(0.043, 0.0051) + 0.31).r);
	col = mix(col, rust * 1.1, (1.0 - tears) * (drum ? 0.42 : 0.20));
	col *= look.r * (0.46 + 0.74 * big) * (0.44 + 0.92 * runs) * (0.72 + 0.50 * fine);
	float px = max(fwidth(wall.x), fwidth(wall.y));
	vec2 slab = drum ? vec2(23.56, 17.0) : vec2(6.2, 2.9);
	vec2 joint = abs(fract(wall / slab) - 0.5) * slab;
	float line = 1.0 - smoothstep(0.10, 0.10 + max(px, 0.05), min(slab.x * 0.5 - joint.x, slab.y * 0.5 - joint.y));
	col *= 1.0 - (drum ? 0.24 : 0.36) * line * (1.0 - smoothstep(1.0, 4.0, px));
	vec3 fire = vec3(0.0);
	if (look.g > 0.001 && abs(n.y) < 0.4) {
		vec2 pane = vec2(3.1, 2.9);
		vec2 id = floor(wall / pane);
		vec2 f = fract(wall / pane);
		float open = step(0.24, f.x) * step(f.x, 0.76) * step(0.28, f.y) * step(f.y, 0.78);
		float seen = open * (1.0 - smoothstep(2.4, 6.0, px));
		col = mix(col, vec3(0.018, 0.026, 0.034), 0.86 * seen + 0.20 * smoothstep(2.4, 6.0, px));
		float dice = hash(id + floor(look.r * 91.0));
		float lit = step(1.0 - look.g, dice) * step(front_z + 60.0 * fract(dice * 313.0), at.z);
		fire = mix(vec3(1.0, 0.58, 0.24), vec3(1.0, 0.76, 0.46), fract(dice * 57.0)) * lit * seen * (0.72 + 0.5 * fract(dice * 131.0));
	}
	float lying = smoothstep(0.34, 0.66, n.y + (fine - 0.5) * 0.5);
	float dust = smoothstep(0.62, 0.86, fine * 0.55 + big * 0.55) * 0.20;
	col = mix(col, snow * (0.82 + 0.26 * big), max(lying, dust * step(-0.2, n.y)));
	float facing = max(dot(n, normalize(key_dir)), 0.0);
	vec3 light = shade * (0.74 + 0.30 * n.y) + key * facing + glow * (0.42 + 0.58 * max(n.y, 0.0) + 0.50 * max(-n.z, 0.0));
	float deep = smoothstep(dark_to, dark_from, at.y);
	fire += lamps * (0.55 + 0.75 * runs) * max(n.z, 0.0);
	ALBEDO = col * light * mix(0.30, 1.0, deep) + fire;
}
