class_name GutOrgan
extends Node3D


enum Kind { HEART, BOWEL, LIVER, SACS, SINEW, LUNGS }

const BITS := 6
const BIT_SEC := 1.5
const BIT_FALL := 13.0
const WALL := 5.2
const COLORS: Array[Array] = [
	[Color(0.13, 0.010, 0.018), Color(0.50, 0.040, 0.050), Color(0.46, 0.24, 0.17)],
	[Color(0.30, 0.095, 0.085), Color(0.66, 0.33, 0.27), Color(0.74, 0.52, 0.37)],
	[Color(0.080, 0.014, 0.012), Color(0.27, 0.050, 0.034), Color(0.31, 0.11, 0.06)],
	[Color(0.27, 0.17, 0.045), Color(0.60, 0.46, 0.16), Color(0.74, 0.64, 0.34)],
	[Color(0.40, 0.27, 0.21), Color(0.74, 0.60, 0.49), Color(0.80, 0.70, 0.56)],
	[Color(0.26, 0.070, 0.080), Color(0.61, 0.25, 0.25), Color(0.66, 0.40, 0.36)],
]

static var _shapes: Dictionary = {}

var kind: int = Kind.HEART
var depth: float = 0.0
var reach: float = 3.6
var whole: bool = true

var _body: MeshInstance3D
var _rest: MeshInstance3D
var _bits: Array[MeshInstance3D] = []
var _bit_vel: Array[Vector3] = []
var _bit_spin: Array[Vector3] = []
var _t: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	if not _shapes.has(kind):
		_shapes[kind] = _build_shapes(kind)
	var mat := GoreFx.make_flesh(Vector2(2.0, 2.0), 0.42)
	mat.set_shader_parameter(&"deep", COLORS[kind][0])
	mat.set_shader_parameter(&"wet", COLORS[kind][1])
	mat.set_shader_parameter(&"fat", COLORS[kind][2])
	var set_: Dictionary = _shapes[kind]
	_body = _hang(set_["whole"], mat)
	_rest = _hang(set_["rest"], mat)
	for i in BITS:
		var bit := _hang((set_["bits"] as Array)[i], mat)
		_bits.append(bit)
		_bit_vel.append(Vector3.ZERO)
		_bit_spin.append(Vector3.ZERO)
	_phase = depth
	reset()


func _hang(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func reset() -> void:
	whole = true
	_t = 0.0
	_body.visible = true
	_rest.visible = false
	for bit in _bits:
		bit.visible = false


func smash(vel: Vector3) -> void:
	whole = false
	_t = 0.0
	_body.visible = false
	_rest.visible = true
	var way := vel.normalized()
	for i in BITS:
		var a := TAU * (float(i) + randf() * 0.6) / float(BITS)
		var out := (global_basis.x * cos(a) + global_basis.y * sin(a))
		_bits[i].visible = true
		_bits[i].global_position = global_position + out * randf_range(0.5, 1.5) + way * randf_range(0.0, 1.5)
		_bit_vel[i] = way * vel.length() * randf_range(0.62, 1.16) + out * randf_range(2.0, 8.0) + Vector3(0.0, randf_range(1.0, 5.0), 0.0)
		_bit_spin[i] = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
	GoreFx.of(self).burst(global_position + way * 2.5, way, 0.62)


func _process(delta: float) -> void:
	if whole:
		var beat := pow(maxf(sin(Time.get_ticks_msec() * 0.0052 - _phase * 0.4), 0.0), 3.0)
		match kind:
			Kind.HEART:
				_body.scale = Vector3.ONE * (1.0 + 0.16 * beat)
			Kind.LUNGS:
				_body.scale = Vector3(1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.0031 + _phase), 1.0, 1.0 + 0.14 * sin(Time.get_ticks_msec() * 0.0031 + _phase))
			Kind.SACS:
				_body.scale = Vector3.ONE * (1.0 + 0.05 * beat)
			_:
				_body.position.y = 0.12 * sin(Time.get_ticks_msec() * 0.0024 + _phase)
		return
	if _t >= BIT_SEC:
		return
	_t += delta
	var gone := _t >= BIT_SEC
	for i in BITS:
		_bit_vel[i].y -= BIT_FALL * delta
		_bits[i].global_position += _bit_vel[i] * delta
		_bits[i].rotation += _bit_spin[i] * delta
		_bits[i].scale = Vector3.ONE * (1.0 - smoothstep(BIT_SEC * 0.7, BIT_SEC, _t) * 0.95)
		if gone:
			_bits[i].visible = false


static func _open() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	return st


static func _close(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	return st.commit()


static func _add_grid(st: SurfaceTool, rows: Array) -> void:
	for i in rows.size() - 1:
		for j in (rows[i] as Array).size() - 1:
			for v: Array in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.set_uv(v[1])
				st.set_color(Color(0.0, 0.0, 0.0))
				st.add_vertex(v[0])


static func _add_blob(st: SurfaceTool, at: Vector3, size: Vector3, lumps: float, turn: float = 0.0, taper: float = 0.0) -> void:
	var rows := []
	for i in 10:
		var row := []
		var v := PI * float(i) / 9.0
		for j in 13:
			var a := TAU * float(j % 12) / 12.0
			var way := Vector3(cos(a) * sin(v), -cos(v), sin(a) * sin(v))
			var r := 1.0 + lumps * (sin(a * 3.0 + v * 4.0 + turn) * 0.6 + sin(a * 2.0 - v * 5.0 + turn * 2.0) * 0.4) * sin(v)
			var p := way * r * size
			p.x *= 1.0 + taper * way.y
			p.z *= 1.0 + taper * way.y
			row.append([at + p.rotated(Vector3.BACK, turn * 0.3), Vector2(float(j) / 12.0 * 2.0, float(i) / 9.0)])
		rows.append(row)
	_add_grid(st, rows)


static func _add_tube(st: SurfaceTool, points: Array, r0: float, r1: float, rings: float = 0.0) -> void:
	var rows := []
	var count := points.size()
	var side := Vector3.ZERO
	for i in count:
		var ahead: Vector3 = ((points[mini(i + 1, count - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = ahead.cross(Vector3(0.21, 0.35, 0.91)).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		var up := ahead.cross(side)
		var f := float(i) / float(count - 1)
		var r := lerpf(r0, r1, f) * (1.0 + rings * sin(float(i) * PI * 0.5))
		var row := []
		for j in 9:
			var a := TAU * float(j % 8) / 8.0
			row.append([(points[i] as Vector3) + (side * cos(a) + up * sin(a)) * r, Vector2(float(j) / 8.0, float(i) * 0.22)])
		rows.append(row)
	_add_grid(st, rows)


static func _get_line(from: Vector3, to: Vector3, count: int, sag: Vector3) -> Array:
	var out := []
	for i in count:
		var f := float(i) / float(count - 1)
		out.append(from.lerp(to, f) + sag * 4.0 * f * (1.0 - f))
	return out


static func _get_bowel() -> Array:
	var out := []
	for i in 65:
		var f := float(i) / 64.0
		var fold := sin(PI * f)
		out.append(Vector3(lerpf(-WALL, WALL, f) + sin(f * TAU * 4.0) * 0.95 * fold, sin(f * TAU * 2.5 + 0.6) * 1.35 * fold + 0.3, cos(f * TAU * 4.0) * 0.85 * fold))
	return out


static func _build_shapes(what: int) -> Dictionary:
	var body := _open()
	var rest := _open()
	var bits := []
	match what:
		Kind.HEART:
			_add_blob(body, Vector3.ZERO, Vector3(1.35, 1.65, 1.2), 0.09, 0.7, 0.24)
			_add_blob(body, Vector3(0.75, 0.75, 0.25), Vector3(0.8, 0.85, 0.75), 0.06, 1.9)
			for q: Array in [[Vector3(-0.3, 1.2, 0.0), Vector3(-1.9, WALL, 0.3), 0.40], [Vector3(0.6, 1.2, 0.2), Vector3(1.6, WALL, -0.4), 0.32], [Vector3(-0.9, -0.6, 0.0), Vector3(-WALL, -1.6, 0.0), 0.20], [Vector3(0.9, -0.8, 0.0), Vector3(WALL, -1.0, 0.2), 0.20]]:
				_add_tube(body, _get_line(q[0], q[1], 9, Vector3(0.0, -0.25, 0.2)), q[2], float(q[2]) * 1.4)
				_add_tube(rest, _get_line((q[0] as Vector3).lerp(q[1], 0.55), q[1], 6, Vector3(0.0, -0.3, -0.3)), float(q[2]) * 0.7, float(q[2]) * 1.4)
		Kind.BOWEL:
			var line := _get_bowel()
			_add_tube(body, line, 0.50, 0.50, 0.10)
			_add_tube(rest, line.slice(0, 13), 0.50, 0.42, 0.10)
			_add_tube(rest, line.slice(52, 65), 0.42, 0.50, 0.10)
		Kind.LIVER:
			_add_blob(body, Vector3(-0.5, 0.0, 0.0), Vector3(2.0, 1.15, 0.95), 0.07, 0.4)
			_add_blob(body, Vector3(1.4, -0.25, 0.1), Vector3(1.35, 0.8, 0.7), 0.08, 2.2)
			_add_blob(body, Vector3(0.4, -0.95, 0.45), Vector3(0.42, 0.62, 0.42), 0.03, 0.0)
			for q: Array in [[Vector3(-1.2, 0.8, 0.0), Vector3(-2.2, WALL, 0.0), 0.24], [Vector3(1.2, 0.4, 0.0), Vector3(2.2, WALL, 0.0), 0.22]]:
				_add_tube(body, _get_line(q[0], q[1], 7, Vector3(0.0, 0.0, 0.3)), q[2], float(q[2]) * 1.7)
				_add_tube(rest, _get_line((q[0] as Vector3).lerp(q[1], 0.5), q[1], 5, Vector3(0.0, 0.0, -0.4)), float(q[2]) * 0.6, float(q[2]) * 1.7)
		Kind.SACS:
			for i in 9:
				var a := TAU * float(i) * 0.382
				var far := 0.35 + 0.17 * float(i)
				var r := 0.92 - 0.055 * float(i)
				var at := Vector3(cos(a) * far, sin(a) * far * 0.9, sin(float(i) * 2.3) * 0.7)
				_add_blob(body, at, Vector3(r, r * 1.12, r), 0.04, float(i))
				if i % 2 == 0:
					var edge := Vector3(cos(a), sin(a), 0.0) * WALL
					_add_tube(body, _get_line(at, edge, 7, Vector3(0.0, -0.3, 0.0)), 0.10, 0.24)
					_add_tube(rest, _get_line(at.lerp(edge, 0.5), edge, 5, Vector3(0.0, -0.5, -0.3)), 0.07, 0.24)
		Kind.SINEW:
			for i in 7:
				var a := PI * float(i) / 7.0 + 0.2
				var shift := Vector3(-sin(a), cos(a), 0.0) * (float(i % 3) - 1.0) * 0.9 + Vector3(0.0, 0.0, float(i) * 0.24 - 0.8)
				var end := Vector3(cos(a), sin(a), 0.0) * WALL
				for s: float in [-1.0, 1.0]:
					_add_tube(body, _get_line(shift, end * s + shift * 0.4, 7, Vector3.ZERO), 0.09, 0.32)
					_add_tube(rest, _get_line((end * s + shift * 0.4) * 0.62, end * s + shift * 0.4, 5, Vector3(0.0, -0.4, -0.5)), 0.04, 0.32)
		Kind.LUNGS:
			for s: float in [-1.0, 1.0]:
				_add_blob(body, Vector3(s * 1.35, -0.3, 0.0), Vector3(1.05, 1.95, 0.95), 0.07, s + 1.4, -0.22)
				_add_tube(body, _get_line(Vector3(0.0, 1.9, 0.0), Vector3(s * 1.2, 0.5, 0.0), 6, Vector3.ZERO), 0.28, 0.20, 0.10)
			_add_tube(body, _get_line(Vector3(0.0, 1.8, 0.0), Vector3(0.0, WALL, 0.0), 14, Vector3.ZERO), 0.36, 0.42, 0.14)
			_add_tube(rest, _get_line(Vector3(0.0, 3.0, 0.0), Vector3(0.0, WALL, 0.0), 9, Vector3(0.0, 0.0, -0.3)), 0.36, 0.42, 0.14)
	for i in BITS:
		var bit := _open()
		if what == Kind.BOWEL or what == Kind.SINEW:
			var thick := 0.46 if what == Kind.BOWEL else 0.13
			var line := []
			for k in 9:
				var f := float(k) / 8.0 - 0.5
				line.append(Vector3(f * (1.6 + 0.25 * float(i)), sin(f * 5.0 + float(i)) * 0.35, cos(f * 4.0 + float(i) * 2.0) * 0.3))
			_add_tube(bit, line, thick, thick * 0.85, 0.10)
		else:
			var r := 0.36 + 0.09 * float((i * 5) % BITS)
			_add_blob(bit, Vector3.ZERO, Vector3(r * 1.3, r, r * 0.9), 0.20, float(i) * 1.7)
		bits.append(_close(bit))
	return {"whole": _close(body), "rest": _close(rest), "bits": bits}
