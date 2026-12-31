shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float line = 2.0;
uniform float tilt = 0.0;
uniform float wet = 0.0;
uniform float choke = 0.0;
uniform float beat = 0.0;
uniform vec3 murk : source_color = vec3(0.17, 0.21, 0.13);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 3.0;
	vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
	float t = TIME;
	float edge = line + (uv.x - 0.5) * tilt + 0.018 * sin(uv.x * 9.0 + t * 5.0) + 0.012 * sin(uv.x * 23.0 - t * 7.0);
	float under = step(edge, uv.y);
	float rim = 1.0 - smoothstep(0.0, 0.022, abs(uv.y - edge));
	vec2 warp = vec2(0.0);
	warp.x = (sin(uv.y * 14.0 + t * 2.3) * 0.006 + sin(uv.y * 31.0 - t * 3.1) * 0.003) * under;
	warp.y = (cos(uv.x * 11.0 + t * 1.9) * 0.007) * under;
	vec2 cell = vec2(uv.x * 26.0, uv.y * 9.0 + t * (0.35 + 0.5 * hash(vec2(floor(uv.x * 26.0), 3.0))));
	float drop = smoothstep(1.0 - 0.42 * wet, 1.0, noise(cell * vec2(1.0, 0.8))) * wet * (1.0 - under);
	warp += vec2(drop * 0.018, -drop * 0.030);
	vec2 at = clamp(SCREEN_UV + warp, vec2(0.002), vec2(0.998));
	vec3 col = texture(screen_tex, at).rgb;
	vec3 soft = col;
	vec2 wide = SCREEN_PIXEL_SIZE * 5.0;
	soft += texture(screen_tex, at + vec2(wide.x, wide.y)).rgb + texture(screen_tex, at + vec2(-wide.x, wide.y)).rgb + texture(screen_tex, at + vec2(wide.x, -wide.y)).rgb + texture(screen_tex, at - wide).rgb;
	soft /= 5.0;
	float grey = dot(soft, vec3(0.3, 0.55, 0.15));
	float silt = noise(uv * vec2(70.0, 42.0) + vec2(t * 0.9, -t * 0.5)) * noise(uv * vec2(190.0, 110.0) + vec2(-t * 1.6, t * 1.1));
	vec3 below = mix(soft, vec3(grey), 0.35) * vec3(0.40, 0.50, 0.33);
	below = below / (1.0 + 0.9 * grey) + murk * (0.22 + 0.20 * grey);
	below += vec3(0.34, 0.35, 0.24) * smoothstep(0.56, 0.74, silt) * 0.22;
	col = mix(col, below, under);
	col = mix(col, vec3(0.66, 0.72, 0.60), rim * 0.55 * step(-0.05, line) * step(line, 1.05));
	col += drop * 0.05;
	vec2 c = (uv - 0.5) * vec2(1.25, 1.0);
	float hole = mix(1.05, 0.16, smoothstep(0.0, 1.0, choke)) + 0.06 * beat;
	float shut = smoothstep(hole * 0.55, hole, length(c) + (noise(uv * 9.0 + t * 0.6) - 0.5) * 0.10) * smoothstep(0.0, 0.18, choke);
	col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))), choke * 0.7);
	col += vec3(0.30, 0.015, 0.01) * beat * choke * smoothstep(0.15, 0.75, length(c));
	col = mix(col, vec3(0.012, 0.004, 0.004), clamp(shut, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
