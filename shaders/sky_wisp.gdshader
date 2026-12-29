shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.86, 0.89, 0.90);
uniform float amount = 0.0;
uniform float slide = 0.0;
uniform vec3 centre = vec3(0.0);
uniform vec3 room = vec3(110.0, 70.0, 190.0);
uniform float strength = 0.34;

varying float fade;

void vertex() {
	vec3 p = INSTANCE_CUSTOM.xyz * room * 2.0;
	p.z += slide * (0.75 + 0.5 * INSTANCE_CUSTOM.w);
	p = mod(p - centre + room, room * 2.0) - room;
	vec3 at = centre + p;
	vec3 along = vec3(0.0, 0.0, 1.0);
	vec3 way = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side = normalize(cross(along, way));
	float wide = mix(1.6, 9.0, INSTANCE_CUSTOM.w * INSTANCE_CUSTOM.w);
	vec3 q = at + side * VERTEX.x * wide + along * VERTEX.y * mix(26.0, 64.0, fract(INSTANCE_CUSTOM.w * 7.3));
	vec3 k = abs(p) / room;
	float off = length(cross(at - CAMERA_POSITION_WORLD, along));
	fade = (1.0 - smoothstep(0.6, 1.0, max(k.x, max(k.y, k.z)))) * smoothstep(5.0, 20.0, off) * mix(1.0, 0.35, INSTANCE_CUSTOM.w);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(q, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = pow(max(1.0 - abs(p.x), 0.0), 1.8) * pow(max(1.0 - abs(p.y), 0.0), 1.2);
	ALBEDO = tint;
	ALPHA = a * fade * amount * strength;
}
