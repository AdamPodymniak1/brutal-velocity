shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.93, 0.78);
uniform float strength : hint_range(0.0, 2.0) = 0.8;
uniform float grow_from = 24.0;
uniform float grow_max = 3.2;
uniform float seen_until = 190.0;

varying float fade;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist = distance(centre, CAMERA_POSITION_WORLD);
	float grow = clamp(dist / grow_from, 1.0, grow_max);
	fade = (1.0 - smoothstep(seen_until * 0.55, seen_until, dist)) * smoothstep(2.0, 7.0, dist);
	vec3 view_centre = (VIEW_MATRIX * vec4(centre, 1.0)).xyz;
	view_centre *= max(dist - 1.4, 0.2) / max(dist, 0.2);
	POSITION = PROJECTION_MATRIX * vec4(view_centre + vec3(VERTEX.xy * grow, 0.0), 1.0);
}

void fragment() {
	vec2 p = (floor(UV * 30.0) + 0.5) / 30.0 * 2.0 - 1.0;
	float r = length(p);
	float core = 1.0 - smoothstep(0.05, 0.24, r);
	float glow = pow(clamp(1.0 - r, 0.0, 1.0), 2.6);
	float streak = pow(clamp(1.0 - abs(p.x), 0.0, 1.0), 2.0) * (1.0 - smoothstep(0.02, 0.10, abs(p.y)));
	ALBEDO = tint * (core * 0.9 + glow * 0.75 + streak * 0.35) * strength * fade;
	ALPHA = 1.0;
}
