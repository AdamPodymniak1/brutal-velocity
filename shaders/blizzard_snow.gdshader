shader_type particles;

const int ROOMS = 32;

uniform vec3 hub;
uniform vec3 span = vec3(46.0, 26.0, 46.0);
uniform vec3 wind = vec3(-14.0, -4.0, 3.0);
uniform vec3 carry = vec3(0.0);
uniform float streak = 0.030;
uniform float thick = 1.0;
uniform int rooms = 0;
uniform vec3 room_lo[ROOMS];
uniform vec3 room_hi[ROOMS];

uint mixed(uint n) {
	n = (n ^ 61u) ^ (n >> 16u);
	n *= 9u;
	n = n ^ (n >> 4u);
	n *= 0x27d4eb2du;
	return n ^ (n >> 15u);
}

float dice(uint n) {
	return float(mixed(n)) / 4294967295.0;
}

void start() {
	vec3 seat = vec3(dice(INDEX * 7u + 1u), dice(INDEX * 7u + 2u), dice(INDEX * 7u + 3u)) - 0.5;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = hub + seat * span;
	CUSTOM = vec4(dice(INDEX * 7u + 4u), dice(INDEX * 7u + 5u), dice(INDEX * 7u + 6u), 0.0);
}

void process() {
	float pace = mix(0.72, 1.30, CUSTOM.x);
	float sway = TIME * mix(1.2, 3.4, CUSTOM.y) + CUSTOM.z * 6.283;
	vec3 go = wind * pace + vec3(cos(sway), sin(sway * 1.3) * 0.6, sin(sway)) * (0.9 + length(wind) * 0.05);
	vec3 at = TRANSFORM[3].xyz + go * DELTA;
	vec3 off = at - hub;
	off = mod(off + span * 0.5, span) - span * 0.5;
	at = hub + off;
	float seen = step(CUSTOM.y, thick);
	for (int i = 0; i < rooms; i++) {
		if (all(greaterThan(at, room_lo[i])) && all(lessThan(at, room_hi[i]))) {
			seen = 0.0;
		}
	}
	vec3 rush = go - carry;
	float pace_now = max(length(rush), 0.001);
	vec3 along = rush / pace_now;
	vec3 sight = normalize(off + vec3(0.0001));
	vec3 side = cross(along, sight);
	side = length(side) > 0.02 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	seen *= smoothstep(1.3, 2.6, length(off));
	float wide = mix(0.016, 0.040, CUSTOM.z) * seen;
	float tall = max(wide, min(pace_now * streak, 1.1) * seen);
	TRANSFORM[0].xyz = side * wide;
	TRANSFORM[1].xyz = along * tall;
	TRANSFORM[2].xyz = cross(side, along) * max(wide, 0.0001);
	TRANSFORM[3].xyz = at;
}
