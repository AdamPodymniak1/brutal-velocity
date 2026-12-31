shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, skip_vertex_transform;

uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform float glow = 0.05;
uniform float cap = 0.80;
uniform float clear_near = 0.0;
varying vec2 cell;
varying float shade;
varying float depth;
varying float cut;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 view = CAMERA_POSITION_WORLD - at;
	depth = length(view);
	view /= max(depth, 0.001);
	float facing = dot(axis, view);
	float frame = INSTANCE_CUSTOM.x;
	vec3 up = axis;
	vec3 side = cross(axis, view);
	if (facing > 0.68) {
		frame = 8.0 + mod(frame * 3.0 + floor(INSTANCE_CUSTOM.w * 64.0), 8.0);
		vec3 lean = axis - view * facing;
		up = normalize(lean + INV_VIEW_MATRIX[1].xyz * 0.12 + INV_VIEW_MATRIX[0].xyz * (INSTANCE_CUSTOM.w - 0.5) * 0.3);
		side = cross(up, view);
	}
	side = normalize(side + vec3(0.0001)) * INSTANCE_CUSTOM.z;
	float size = abs(INSTANCE_CUSTOM.y) * 1.72;
	cut = INSTANCE_CUSTOM.y < 0.0 ? 0.70 : 2.0;
	vec3 spot = at + (side * VERTEX.x + up * (VERTEX.y + 0.14)) * size;
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(view, 0.0)).xyz);
	cell = vec2(mod(frame, 8.0), floor(frame / 8.0));
	shade = fract(INSTANCE_CUSTOM.w * 7.31);
}

void fragment() {
	vec2 at = clamp(UV, vec2(0.004), vec2(0.996));
	vec4 col = textureGrad(sheet, (cell + at) / vec2(8.0, 2.0), dFdx(UV) / vec2(8.0, 2.0) * 0.6, dFdy(UV) / vec2(8.0, 2.0) * 0.6);
	if (col.a < 0.5 || UV.y > cut) {
		discard;
	}
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (depth < clear_near && depth / clear_near < grain) {
		discard;
	}
	ALBEDO = col.rgb * mix(0.62, 1.0, shade);
	EMISSION = col.rgb * glow;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	vec3 beam = (0.35 + 0.65 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR / PI;
	float power = max(beam.r, max(beam.g, beam.b));
	vec3 hue = beam / max(power, 0.0001);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(vec3(1.0), hue, 0.45) * (1.0 - exp(-power * 1.5)) * cap);
}
