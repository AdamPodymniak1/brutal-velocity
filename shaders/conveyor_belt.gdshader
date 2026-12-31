shader_type spatial;
render_mode diffuse_burley;

uniform vec2 belt_size = vec2(6.0, 40.0);
uniform float pace = 6.0;
uniform vec3 rubber : source_color = vec3(0.075, 0.070, 0.064);
uniform vec3 worn : source_color = vec3(0.20, 0.175, 0.145);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 at = vec2((UV.x - 0.5) * belt_size.x, UV.y * belt_size.y + TIME * pace);
	vec2 px = floor(at * 22.0) / 22.0;
	float side = abs(px.x) / (belt_size.x * 0.5);
	float rib = step(fract((px.y - abs(px.x) * 0.55) / 1.6), 0.16);
	float dust = hash21(floor(vec2(px.x, mod(px.y, 48.0)) * 11.0));
	float patchy = hash21(floor(vec2(px.x * 0.8, mod(px.y, 48.0) * 0.6)));
	vec3 col = mix(rubber, worn, 0.20 * dust + 0.35 * step(0.72, patchy) * dust);
	col = mix(col, worn * 1.5, rib * 0.75);
	col *= 1.0 - 0.45 * step(0.94, side);
	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
