shader_type particles;
render_mode disable_velocity;

uniform float hurry = 1.0;

void start() {
	USERDATA1 = vec4(0.0, 0.0, length(TRANSFORM[0].xyz), CUSTOM.w * 6.2832);
}

void process() {
	int motion = int(CUSTOM.x + 0.5) / 32;
	float seed = CUSTOM.w;
	float size = USERDATA1.z;
	bool resting = USERDATA1.y > 0.5;
	USERDATA1.x += DELTA * (resting ? hurry : 1.0);
	float age = USERDATA1.x;
	if (age > CUSTOM.z) {
		ACTIVE = false;
	}
	vec3 pos = TRANSFORM[3].xyz;
	if (!resting) {
		float g = 23.0;
		float drag = 0.4;
		if (motion == 1) {
			g = 5.4;
			drag = 2.3;
		} else if (motion == 2) {
			g = 18.0;
			drag = 0.3;
		} else if (motion == 3) {
			g = 2.4;
			drag = 3.0;
		} else if (motion == 4) {
			g = 16.0;
			drag = 1.2;
		}
		VELOCITY.y -= g * DELTA;
		VELOCITY *= max(0.0, 1.0 - drag * DELTA);
		vec3 move = VELOCITY;
		if (motion == 1 || motion == 3) {
			float t = age * (3.2 + seed * 2.6) + seed * 40.0;
			move += vec3(sin(t), 0.4 * sin(t * 2.0), cos(t * 0.83)) * (motion == 1 ? 2.0 : 0.9) * min(1.0, age * 2.0);
		}
		pos += move * DELTA;
		USERDATA1.w += DELTA * (seed - 0.5) * (motion == 1 ? 13.0 : 24.0);
		float lift = motion == 1 ? 0.03 : size * 0.34;
		if (pos.y < CUSTOM.y + lift && pos.y > CUSTOM.y - 2.5) {
			pos.y = CUSTOM.y + lift;
			if (motion == 2) {
				ACTIVE = false;
			} else if (VELOCITY.y < -2.6 && motion != 1) {
				VELOCITY.y *= -0.36;
				VELOCITY.xz *= 0.6;
			} else {
				USERDATA1.y = 1.0;
			}
		}
	}
	float s = size * clamp((CUSTOM.z - age) / 0.35, 0.02, 1.0);
	float a = USERDATA1.w;
	if (motion == 1) {
		vec3 axis = normalize(vec3(sin(seed * 91.0), 0.35, cos(seed * 57.0)));
		float lean = USERDATA1.y > 0.5 ? 0.0 : a;
		float c = cos(lean);
		float n = sin(lean);
		vec3 u = vec3(cos(seed * 30.0), 0.0, sin(seed * 30.0));
		vec3 w = vec3(-u.z, 0.0, u.x);
		TRANSFORM[0].xyz = (u * c + cross(axis, u) * n + axis * dot(axis, u) * (1.0 - c)) * s;
		TRANSFORM[1].xyz = (w * c + cross(axis, w) * n + axis * dot(axis, w) * (1.0 - c)) * s;
		TRANSFORM[2].xyz = normalize(cross(TRANSFORM[0].xyz, TRANSFORM[1].xyz)) * s;
	} else if (motion == 2 || motion == 4) {
		float v = length(VELOCITY);
		vec3 d = v > 0.05 ? VELOCITY / v : vec3(0.0, 1.0, 0.0);
		TRANSFORM[0].xyz = vec3(s, 0.0, 0.0);
		TRANSFORM[1].xyz = d * s * (1.0 + v * (motion == 4 ? 0.24 : 0.16));
		TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
	} else {
		TRANSFORM[0].xyz = vec3(cos(a), sin(a), 0.0) * s;
		TRANSFORM[1].xyz = vec3(-sin(a), cos(a), 0.0) * s;
		TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
	}
	TRANSFORM[3].xyz = pos;
}
