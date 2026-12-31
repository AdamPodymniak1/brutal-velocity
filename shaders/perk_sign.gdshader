shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform float side = 1.0;
uniform float glow = 0.16;
uniform bool facing = false;
uniform float cap = 0.62;
varying vec3 spot;
varying float front;

void vertex() {
	spot = VERTEX;
	front = NORMAL.z;
	if (facing) {
		vec3 back = INV_VIEW_MATRIX[2].xyz;
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), back));
		vec3 z = normalize(cross(x, vec3(0.0, 1.0, 0.0)));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec2 at = clamp(spot.xy / side + 0.5, vec2(0.001), vec2(0.999));
	at.x = front < 0.0 ? 1.0 - at.x : at.x;
	float beat = mod(floor(TIME * 3.5), 5.0);
	float pose = min(beat, 2.0);
	vec2 uv = vec2((at.x + pose) / 3.0, 1.0 - at.y);
	vec2 slope = vec2(at.x / 3.0, at.y);
	vec4 col = textureGrad(sheet, uv, dFdx(slope), dFdy(slope));
	if (col.a < 0.5) {
		discard;
	}
	vec3 tone = abs(front) > 0.5 ? col.rgb : vec3(0.08, 0.07, 0.06);
	ALBEDO = tone;
	EMISSION = tone * glow;
	ROUGHNESS = 0.8;
}

void light() {
	vec3 beam = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	float power = max(beam.r, max(beam.g, beam.b));
	vec3 hue = beam / max(power, 0.0001);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(vec3(1.0), hue, 0.30) * (1.0 - exp(-power * 1.6)) * cap);
}
