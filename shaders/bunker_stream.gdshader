shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.20, 0.22, 0.17);
uniform vec3 foam : source_color = vec3(0.72, 0.76, 0.68);
uniform float front = 0.0;
uniform float tide = -1000.0;

varying vec3 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (at.y < tide + 0.06) {
		discard;
	}
	float steep = COLOR.r;
	float t = floor(TIME * 24.0) / 24.0;
	float x = floor(UV.x * 88.0) / 88.0;
	float v = floor((UV.y - t) * 90.0) / 90.0;
	float sway = (noise(vec2(x * 4.0, v * 1.7)) - 0.5) * 0.22 + (noise(vec2(x * 9.0, v * 4.0)) - 0.5) * 0.07;
	float body = noise(vec2((x + sway) * 6.0, v * 2.0));
	float line = noise(vec2((x + sway) * 30.0, v * 5.0));
	float fine = noise(vec2((x + sway) * 58.0, v * 13.0));
	float edge = min(UV.x, 1.0 - UV.x) * 2.0;
	float keep = mix(0.38, 1.10, steep) + 0.22 * (1.0 - smoothstep(0.0, 0.35, edge));
	float lead = front - UV.y;
	keep *= smoothstep(0.0, 0.12, lead);
	if (body * 0.75 + fine * 0.25 > keep) {
		discard;
	}
	float white = smoothstep(0.52, 0.95, line * 0.7 + fine * 0.3) * mix(0.25, 0.75, steep);
	white += smoothstep(0.60, 0.80, body) * smoothstep(0.35, 0.75, fine) * 0.35 * steep;
	white += (1.0 - smoothstep(0.0, 0.25, lead)) * 0.7;
	white += (1.0 - smoothstep(0.0, 0.22, at.y - tide)) * step(0.45, fine) * 0.6;
	white = clamp(white, 0.0, 1.0);
	ALBEDO = mix(deep * (0.55 + 0.6 * body + 0.35 * line), foam, white);
	ROUGHNESS = mix(0.42, 0.9, white);
	SPECULAR = mix(0.4, 0.1, white);
	vec3 n = normalize(vec3((line - 0.5) * 0.16, 1.0, (fine - 0.5) * 0.16));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, 0.6));
}
