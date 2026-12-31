shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform vec3 pale : source_color = vec3(0.60, 0.54, 0.42);
uniform vec3 stain : source_color = vec3(0.20, 0.135, 0.075);
uniform vec3 deep : source_color = vec3(0.035, 0.022, 0.014);
uniform float grain = 14.0;
uniform float wear = 1.0;
uniform float spread = 0.9;

varying vec3 at;
varying vec3 way;
varying float own;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(41.3, 289.1, 113.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	own = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.71, 0.53)));
	at = VERTEX * length(MODEL_MATRIX[0].xyz) + vec3(own * 17.0);
	way = NORMAL;
}

void fragment() {
	vec3 p = floor(at * grain) / grain;
	float blot = noise(p * spread) * 0.6 + noise(p * spread * 2.7) * 0.4;
	float drip = noise(vec3(p.x * 2.6, p.y * 0.35, p.z * 2.6));
	float fine = noise(p * 6.5);
	float open = COLOR.r;
	float dirt = clamp(smoothstep(0.42, 0.78, blot * 0.6 + drip * 0.5) * 0.75 * wear + (1.0 - open) * 0.95 + (1.0 - COLOR.g) * 0.12, 0.0, 1.0);
	vec3 tone = mix(pale * (0.80 + 0.32 * fine) * (0.86 + 0.22 * own), stain, dirt);
	tone = mix(deep, tone, smoothstep(0.02, 0.42, open));
	float crack = smoothstep(0.030, 0.0, abs(noise(p * 1.7 + 5.0) - 0.5)) * smoothstep(0.45, 0.7, noise(p * 0.8 + 11.0));
	ALBEDO = mix(tone, deep, crack * 0.75 * wear);
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
	AO = mix(0.35, 1.0, open);
}
