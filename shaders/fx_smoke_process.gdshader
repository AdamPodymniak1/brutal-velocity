shader_type particles;
render_mode disable_velocity;

void start() {
	USERDATA1 = vec4(0.0, 0.0, length(TRANSFORM[0].xyz), COLOR.a);
}

void process() {
	USERDATA1.x += DELTA;
	float t = USERDATA1.x / CUSTOM.z;
	if (t >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY *= max(0.0, 1.0 - 3.4 * DELTA);
	vec3 pos = TRANSFORM[3].xyz + (VELOCITY + vec3(0.0, CUSTOM.y, 0.0)) * DELTA;
	float s = USERDATA1.z * mix(0.35, 1.0, sqrt(clamp(t, 0.0, 1.0)));
	float a = CUSTOM.w * 6.2832 + USERDATA1.x * (CUSTOM.w - 0.5) * 1.6;
	TRANSFORM[0].xyz = vec3(cos(a), sin(a), 0.0) * s;
	TRANSFORM[1].xyz = vec3(-sin(a), cos(a), 0.0) * s;
	TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
	TRANSFORM[3].xyz = pos;
	COLOR.a = USERDATA1.w * (1.0 - t) * smoothstep(0.0, 0.05, t);
}
