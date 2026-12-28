shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_world_pos;
uniform vec3 white : source_color = vec3(0.70, 0.64, 0.48);
uniform float dead = 0.0;

varying vec3 v_way;
varying vec3 v_out;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	v_way = normalize(player_world_pos + vec3(0.0, 1.4, 0.0) - centre);
	v_out = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
}

void fragment() {
	float look = dot(normalize(v_out), normalize(v_way));
	vec3 col = white * (0.75 + 0.25 * look);
	col = mix(col, vec3(0.16, 0.10, 0.05), step(0.90, look));
	col = mix(col, vec3(0.003), step(0.965, look));
	ALBEDO = mix(col, vec3(0.20, 0.19, 0.17), dead);
	ROUGHNESS = 0.08 + dead * 0.5;
	SPECULAR = 0.7;
	EMISSION = col * 0.10 * (1.0 - dead);
}
