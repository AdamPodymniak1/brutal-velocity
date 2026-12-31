shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 plate : source_color = vec3(0.16, 0.30, 0.22);
uniform vec3 trim : source_color = vec3(0.80, 0.76, 0.64);
uniform vec2 size = vec2(4.0, 1.4);
uniform float worn = 0.5;
uniform float number = 0.0;
varying vec3 spot;
varying vec3 side;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + number * 0.137);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	spot = VERTEX;
	side = NORMAL;
}

void fragment() {
	float unit = clamp(min(size.x, size.y) / 0.9, 0.34, 1.0);
	float grid = 0.03 * mix(unit, 1.0, 0.35);
	vec2 p = (floor(spot.xy / grid) + 0.5) * grid;
	vec2 gap = size * 0.5 - abs(p);
	float edge = min(gap.x, gap.y);
	vec3 col = mix(plate, trim, step(0.07 * unit, edge) * step(edge, 0.13 * unit));
	float dirt = cloud(p * 1.7) * 0.6 + cloud(p * 6.0) * 0.4;
	col *= 0.74 + 0.40 * dirt;
	float bolt = length(gap - vec2(0.21 * unit)) / unit;
	float chip = cloud(p * 5.0 + 9.0) * 0.55 + cloud(p * 15.0) * 0.45 + smoothstep(0.30, 0.0, edge) * 0.24 + smoothstep(0.22, 0.0, bolt) * 0.30;
	float bare = step(1.05 - worn * 0.42, chip);
	float drip = step(0.72, cloud(vec2(p.x * 14.0, p.y * 0.9))) * smoothstep(0.2, 0.0, gap.y - 0.5 + cloud(vec2(p.x * 9.0, 3.0)) * 0.5) * step(0.0, p.y);
	vec3 rust = mix(vec3(0.17, 0.085, 0.045), vec3(0.34, 0.16, 0.075), cloud(p * 11.0));
	col = mix(col, rust, max(bare, drip * 0.55 * worn));
	col = mix(col, vec3(0.30, 0.28, 0.25), step(bolt, 0.055));
	col = mix(col, vec3(0.10, 0.085, 0.07), step(0.5, 1.0 - abs(side.z)));
	ALBEDO = col;
	EMISSION = col * 0.10;
	ROUGHNESS = 0.8;
}
