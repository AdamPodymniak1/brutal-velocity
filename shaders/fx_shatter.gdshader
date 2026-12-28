shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, skip_vertex_transform;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 size = vec2(1.0);
uniform vec3 push = vec3(0.0);
uniform vec3 side = vec3(1.0, 0.0, 0.0);
uniform vec3 hit = vec3(0.0);
uniform float ground = 0.0;
uniform float reach = 20.0;
uniform float age = 0.0;
uniform float life = 7.0;

const vec2 GRID = vec2(4.0, 5.0);
const float G = 24.0;

varying vec2 spot;
varying flat vec2 mine;

vec4 roll4(vec2 p) {
	vec4 q = vec4(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)), dot(p, vec2(113.5, 271.9)));
	return fract(sin(q) * 43758.5453);
}

vec2 heart(vec2 cell) {
	return (cell + 0.5 + (roll4(cell).xy - 0.5) * 0.84) / GRID;
}

void vertex() {
	mine = INSTANCE_CUSTOM.xy;
	vec4 r = roll4(mine + 7.0);
	vec2 c = heart(mine);
	vec2 corner = (UV - 0.5) * 2.0 / GRID;
	spot = c + corner;
	vec3 from = side * (c.x - 0.5) * size.x + vec3(0.0, (1.0 - c.y) * size.y, 0.0);
	vec3 away = from - hit;
	float near = 1.0 / (1.0 + dot(away, away) * 0.8);
	vec3 depth = cross(side, vec3(0.0, 1.0, 0.0));
	vec3 v = push * (0.22 + 0.5 * r.x + 0.75 * near) + normalize(away + vec3(0.0, 0.05, 0.0)) * (1.2 + 3.6 * r.y) + vec3(0.0, 1.6 + 4.4 * r.z, 0.0) + depth * (r.w - 0.5) * 4.0;
	float low = ground + min(size.x / GRID.x, size.y / GRID.y) * 0.30;
	float drop = max(from.y - low, 0.0);
	float t1 = (v.y + sqrt(v.y * v.y + 2.0 * G * drop)) / G;
	float back = (G * t1 - v.y) * 0.30;
	float t2 = 2.0 * back / G;
	float slid = age < t1 ? age : t1 + (1.0 - exp(-3.6 * (age - t1))) * 0.22;
	vec3 flat_way = vec3(v.x, 0.0, v.z) * slid;
	float far = length(flat_way);
	if (far > reach) {
		flat_way *= reach / far;
	}
	float y;
	if (age < t1) {
		y = from.y + v.y * age - 0.5 * G * age * age;
	} else if (age < t1 + t2) {
		float q = age - t1;
		y = low + back * q - 0.5 * G * q * q;
	} else {
		y = low;
	}
	float turn = (r.x - 0.5) * 19.0 * min(age, t1 + t2);
	float shrink = clamp((life - age) / 0.5, 0.0, 1.0);
	vec2 o = vec2(corner.x * size.x, -corner.y * size.y) * shrink;
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(from.x, 0.0, from.z) + flat_way + vec3(0.0, y, 0.0), 1.0)).xyz;
	VERTEX = at + vec3(o.x * cos(turn) - o.y * sin(turn), o.x * sin(turn) + o.y * cos(turn), 0.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 0.7, 0.0) + vec3(0.0, 0.0, 0.8));
}

void fragment() {
	if (spot.x < 0.0 || spot.x > 1.0 || spot.y < 0.0 || spot.y > 1.0) {
		discard;
	}
	vec2 cell = floor(spot * GRID);
	float best = 99.0;
	float second = 99.0;
	vec2 owner = vec2(-1.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = cell + vec2(float(x), float(y));
			if (c.x < 0.0 || c.y < 0.0 || c.x >= GRID.x || c.y >= GRID.y) {
				continue;
			}
			float d = length((spot - heart(c)) * size);
			if (d < best) {
				second = best;
				best = d;
				owner = c;
			} else if (d < second) {
				second = d;
			}
		}
	}
	vec4 t = texture(tex, spot);
	if (t.a < 0.5 || distance(owner, mine) > 0.1) {
		discard;
	}
	ALBEDO = t.rgb * (second - best < 0.035 ? 0.45 : 1.0);
	ROUGHNESS = 0.9;
}
