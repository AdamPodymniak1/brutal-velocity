shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://shaders/psx_skin.gdshaderinc"

uniform sampler2D skin_tex : filter_nearest, repeat_enable;
uniform vec3 paint : source_color = vec3(0.30, 0.36, 0.33);
uniform vec3 plaster : source_color = vec3(0.46, 0.43, 0.37);
uniform vec3 brick : source_color = vec3(0.30, 0.125, 0.090);
uniform vec3 mortar : source_color = vec3(0.30, 0.28, 0.24);
uniform vec3 burnt : source_color = vec3(0.055, 0.045, 0.040);
uniform vec3 slime : source_color = vec3(0.30, 0.070, 0.050);
uniform vec3 bile : source_color = vec3(0.27, 0.20, 0.095);
uniform vec2 flat_size = vec2(0.0);
uniform vec2 corner = vec2(0.0);
uniform float texels = 14.0;

varying vec3 v_at;
varying vec3 v_way;

float pick(vec2 q) {
	return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	v_at = VERTEX;
	v_way = NORMAL;
}

void fragment() {
	vec3 w = abs(normalize(v_way));
	bool lid = w.y > max(w.x, w.z);
	vec2 q = lid ? v_at.xz : (w.x > w.z ? v_at.zy : v_at.xy);
	vec2 at = CHUNK(q, texels);
	vec4 a = TONES(textureGrad(skin_tex, at * 0.13, dFdx(q) * 0.13, dFdy(q) * 0.13), 6.0);
	vec4 b = TONES(textureGrad(skin_tex, at * 0.47 + 0.3, dFdx(q) * 0.47, dFdy(q) * 0.47), 5.0);
	float raw = COLOR.r;
	float wet = COLOR.g;
	vec3 skin = mix(plaster, paint, step(at.y, 0.1) * (lid ? 0.0 : 1.0)) * (0.62 + 0.55 * a.g);
	skin = mix(skin, plaster * 0.55, step(0.60, b.g * 0.6 + a.r * 0.4));
	if (flat_size.x > 0.0) {
		vec2 grid = vec2((corner.x - v_at.z) / flat_size.x, (corner.y - v_at.y) / flat_size.y);
		vec2 id = floor(grid);
		vec2 in_flat = vec2(w.x > w.z ? fract(grid.x) : fract(at.x / 4.2 + 0.5), fract(grid.y));
		if (COLOR.b > 0.5) {
			float shade = pick(id);
			vec3 paper = shade < 0.25 ? vec3(0.27, 0.31, 0.22) : (shade < 0.5 ? vec3(0.36, 0.28, 0.16) : (shade < 0.75 ? vec3(0.22, 0.27, 0.31) : vec3(0.36, 0.22, 0.19)));
			skin = paper * (0.78 + 0.30 * step(0.5, fract(at.x * 1.6))) * (0.60 + 0.55 * a.g);
			skin = mix(skin, plaster * 0.5, step(in_flat.y, 0.24));
			skin = lid ? vec3(0.23, 0.15, 0.095) * (0.65 + 0.35 * step(0.12, fract(at.x * 1.4)) + 0.3 * b.r) : skin;
		} else if (!lid) {
			vec2 seam = min(in_flat, 1.0 - in_flat) * flat_size;
			skin = paint * (0.60 + 0.45 * a.g) * (0.86 + 0.22 * pick(id + 3.0));
			skin = mix(skin, plaster * 0.60, step(0.64, b.g * 0.55 + a.r * 0.45));
			skin *= 1.0 - 0.55 * step(min(seam.x, seam.y), 0.09);
			vec2 pane = abs(in_flat - vec2(0.5, 0.53)) * flat_size - vec2(1.15, 0.85);
			float hole = max(pane.x, pane.y);
			float broken = pick(id + 9.0);
			vec3 glass = vec3(0.030, 0.036, 0.040) * (0.7 + 0.9 * step(0.62, b.r));
			glass = mix(glass, vec3(0.060, 0.043, 0.028) * (0.6 + 0.5 * step(0.2, fract(at.y * 2.2))), step(0.78, broken));
			glass = mix(glass, plaster * 0.42, step(abs((in_flat.x - 0.5) * flat_size.x), 0.07) * step(broken, 0.55));
			skin = mix(skin, plaster * 0.48, step(hole, 0.17));
			skin = mix(skin, glass, step(hole, 0.0));
		}
	}
	float row = floor(at.y / 0.26);
	vec2 cell = vec2(fract(at.x / 0.52 + 0.5 * mod(row, 2.0)), fract(at.y / 0.26));
	float joint = 1.0 - step(0.12, cell.x) * step(0.20, cell.y);
	vec3 core = mix(brick * (0.60 + 0.75 * fract(sin(row * 12.9 + floor(at.x / 0.52 + 0.5 * mod(row, 2.0)) * 78.2) * 43758.5)), mortar * (0.55 + 0.5 * b.r), lid ? 0.65 : joint);
	float gnaw = raw + (b.r - 0.5) * 0.45;
	vec3 col = mix(skin, core * (0.72 + 0.5 * a.g), step(0.42, gnaw));
	col = mix(col, burnt, (step(0.30, gnaw) - step(0.42, gnaw)) * 0.85);
	float drool = step(0.54, wet + (a.g - 0.5) * 0.55);
	float yellow = step(0.62, b.b * 0.6 + a.b * 0.4);
	col = mix(col, mix(slime, bile, yellow) * (0.55 + 0.75 * b.g), drool * 0.90);
	ALBEDO = col;
	EMISSION = mix(slime, bile, yellow) * drool * 0.03;
	NORMAL = FACET(normalize(NORMAL), 0.8);
	ROUGHNESS = 1.0;
}
